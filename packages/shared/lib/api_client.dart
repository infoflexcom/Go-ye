// Core of the Go-Ye Dart API client.
//
// Deliberately dependency-free: the generated layer (src/models.dart,
// src/operations.dart) needs only a transport function, so this file talks to
// `dart:io`/`dart:convert` directly and compiles with an empty pubspec. The
// transport is also swappable, which is how the Flutter app injects a
// certificate-pinned / offline-capable implementation later.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Thrown for any non-2xx response or transport failure.
class ApiException implements Exception {
  ApiException({
    required this.statusCode,
    required this.message,
    this.code,
    this.body,
  });

  final int statusCode;
  final String message;

  /// Machine-readable reason from the API's error envelope, when present.
  final String? code;
  final Object? body;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isValidation => statusCode == 400 || statusCode == 422;

  @override
  String toString() => 'ApiException($statusCode${code == null ? '' : ' $code'}): $message';
}

/// The raw request a generated operation asks for.
class ApiRequest {
  ApiRequest({
    required this.method,
    required this.url,
    required this.baseUrl,
    required this.headers,
    this.query,
    this.body,
    this.expectStatus,
  });

  final String method;

  /// Path template already interpolated, e.g. `/converts/abc`.
  final String url;
  final String baseUrl;
  final Map<String, String> headers;
  final Map<String, String>? query;
  final Object? body;
  final int? expectStatus;
}

/// A response already decoded from JSON.
class ApiResponse<T> {
  ApiResponse(this.statusCode, this.data);

  final int statusCode;
  final T data;
}

/// Anything that can put an [ApiRequest] on the wire and return decoded JSON.
abstract class ApiTransport {
  Future<Object?> send(ApiRequest request);

  /// Sends a request whose response is *not* JSON — an export (CSV/spreadsheet)
  /// — and returns the body as text. Transports that cannot do this say so,
  /// rather than making every caller guess.
  Future<String> sendText(ApiRequest request) async =>
      throw UnsupportedError('This transport cannot return a raw text body.');

  /// Sends a request whose response is **binary** — a PDF export — and returns the
  /// raw bytes.
  ///
  /// Separate from [sendText] because that one decodes UTF-8, which silently
  /// corrupts any format whose bytes are not text. A PDF that has been through a
  /// UTF-8 decoder still opens, usually, and shows a blank page: a failure that
  /// looks like a layout bug rather than an encoding bug.
  Future<Uint8List> sendBytes(ApiRequest request) async =>
      throw UnsupportedError('This transport cannot return a binary body.');
}

/// Default transport: `dart:io` HttpClient, one connection per request.
class IoApiTransport implements ApiTransport {
  IoApiTransport({HttpClient? client, this.timeout = const Duration(seconds: 30)})
      : _client = client ?? HttpClient();

  final HttpClient _client;
  final Duration timeout;

  @override
  Future<Object?> send(ApiRequest request) async {
    final uri = buildUri(request);
    final req = await _client.openUrl(request.method, uri).timeout(timeout);
    request.headers.forEach(req.headers.set);

    if (request.body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(request.body));
    }

    final res = await req.close().timeout(timeout);
    final text = await utf8.decodeStream(res).timeout(timeout);
    final decoded = text.isEmpty ? null : jsonDecode(text);

    final ok = request.expectStatus == null
        ? res.statusCode >= 200 && res.statusCode < 300
        : res.statusCode == request.expectStatus;

    if (!ok) throw toException(res.statusCode, decoded);
    return decoded;
  }

  @override
  Future<String> sendText(ApiRequest request) async {
    final uri = buildUri(request);
    final req = await _client.openUrl(request.method, uri).timeout(timeout);
    request.headers.forEach(req.headers.set);
    if (request.body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(request.body));
    }
    final res = await req.close().timeout(timeout);
    final text = await utf8.decodeStream(res).timeout(timeout);
    final ok = request.expectStatus == null
        ? res.statusCode >= 200 && res.statusCode < 300
        : res.statusCode == request.expectStatus;
    if (!ok) {
      // An error body is still JSON, so it can be normalised into the same
      // exception type the screens already handle.
      Object? decoded;
      try {
        decoded = text.isEmpty ? null : jsonDecode(text);
      } on FormatException {
        decoded = null;
      }
      throw toException(res.statusCode, decoded);
    }
    return text;
  }

  @override
  Future<Uint8List> sendBytes(ApiRequest request) async {
    final uri = buildUri(request);
    final req = await _client.openUrl(request.method, uri).timeout(timeout);
    request.headers.forEach(req.headers.set);
    final res = await req.close().timeout(timeout);

    final builder = BytesBuilder(copy: false);
    await for (final chunk in res.timeout(timeout)) {
      builder.add(chunk);
    }
    final bytes = builder.takeBytes();

    final ok = request.expectStatus == null
        ? res.statusCode >= 200 && res.statusCode < 300
        : res.statusCode == request.expectStatus;
    if (!ok) {
      // An error body is JSON, so decode it as text only on the failure path — the
      // success path must never run the bytes through a decoder.
      Object? decoded;
      try {
        final text = utf8.decode(bytes);
        decoded = text.isEmpty ? null : jsonDecode(text);
      } on FormatException {
        decoded = null;
      }
      throw toException(res.statusCode, decoded);
    }
    return bytes;
  }

  void close() => _client.close(force: true);
}

/// Drops unset query parameters so the URL only carries what was asked for.
Map<String, String>? buildQuery(Map<String, String?> params) {
  final out = <String, String>{};
  params.forEach((k, v) {
    if (v != null && v.isNotEmpty) out[k] = v;
  });
  return out.isEmpty ? null : out;
}

/// Joins baseUrl + path and appends query parameters, skipping nulls.
Uri buildUri(ApiRequest request) {
  final base = request.baseUrl.endsWith('/')
      ? request.baseUrl.substring(0, request.baseUrl.length - 1)
      : request.baseUrl;
  final path = request.url.startsWith('/') ? request.url : '/${request.url}';
  final uri = Uri.parse('$base$path');
  final query = request.query;
  if (query == null || query.isEmpty) return uri;
  return uri.replace(queryParameters: {
    ...uri.queryParameters,
    ...query.map((k, v) => MapEntry(k, v)),
  });
}

/// Normalises the API error envelope (`{statusCode, message, code}`) into one type.
ApiException toException(int statusCode, Object? decoded) {
  String? code;
  String message = 'Request failed with status $statusCode';

  if (decoded is Map<String, dynamic>) {
    final m = decoded['message'];
    if (m is String && m.isNotEmpty) {
      message = m;
    } else if (m is List && m.isNotEmpty) {
      message = m.map((e) => e.toString()).join(', ');
    }
    final c = decoded['code'];
    if (c is String) code = c;
  }
  return ApiException(
    statusCode: statusCode,
    message: message,
    code: code,
    body: decoded,
  );
}

/// Shared state for every generated operation: base URL, bearer token, transport.
class ApiClient {
  ApiClient({
    required this.baseUrl,
    ApiTransport? transport,
    this.tokenProvider,
    this.onUnauthorized,
  }) : transport = transport ?? IoApiTransport();

  /// e.g. `http://10.0.2.2:3000` for the Android emulator.
  final String baseUrl;
  /// Exposed (not private) because the generated operations live in a separate
  /// library and an extension cannot reach a private field.
  final ApiTransport transport;

  /// Called before each request; lets the app refresh an expired access token.
  final Future<String?> Function()? tokenProvider;

  /// Called on a 401 so the app can force a re-login.
  final void Function()? onUnauthorized;

  String? _bearerToken;

  /// Token used when [tokenProvider] is null (or returns null).
  String? get bearerToken => _bearerToken;

  set bearerToken(String? value) => _bearerToken = value;

  /// Executes a generated request and decodes the body into [T].
  ///
  /// [decode] converts the raw JSON into the model the operation promises; when
  /// it is omitted (a `204 No Content` route) the body is ignored.
  Future<ApiResponse<T>> call<T>(
    ApiRequest Function(String baseUrl, Map<String, String> headers) build, {
    String? bearerToken,
    T Function(Object? json)? decode,
  }) async {
    final token = bearerToken ?? await tokenProvider?.call() ?? _bearerToken;
    final headers = <String, String>{'accept': 'application/json'};
    if (token != null && token.isNotEmpty) {
      headers['authorization'] = 'Bearer $token';
    }

    final request = build(baseUrl, headers);
    try {
      final decoded = await transport.send(request);
      final status = request.expectStatus ?? 200;
      if (decode == null) {
        // A no-content route: `T` is `dynamic` and the body is empty, so there
        // is nothing to cast (a blind `as T` would throw on null).
        return ApiResponse<T>(status, decoded as T);
      }
      return ApiResponse<T>(status, decode(decoded));
    } on ApiException catch (e) {
      if (e.statusCode == 401) onUnauthorized?.call();
      rethrow;
    } on SocketException catch (e) {
      throw ApiException(statusCode: 0, message: 'Network unreachable: ${e.message}');
    } on TimeoutException {
      throw ApiException(statusCode: 0, message: 'The request timed out.');
    } on FormatException catch (e) {
      throw ApiException(
        statusCode: 0,
        message: 'The response was not valid JSON: ${e.message}',
      );
    }
  }

  /// Downloads an export (CSV or the SpreadsheetML `.xls`) as text.
  ///
  /// Kept on the client rather than the generated layer because the generated
  /// operations decode JSON by contract; an export is deliberately not JSON.
  Future<String> downloadText(
    String path, {
    Map<String, String?>? query,
  }) async {
    final token = await tokenProvider?.call() ?? _bearerToken;
    final headers = <String, String>{'accept': '*/*'};
    if (token != null && token.isNotEmpty) {
      headers['authorization'] = 'Bearer $token';
    }
    try {
      return await transport.sendText(
        ApiRequest(
          method: 'GET',
          url: path,
          baseUrl: baseUrl,
          headers: headers,
          query: buildQuery(query ?? const <String, String?>{}),
        ),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) onUnauthorized?.call();
      rethrow;
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 0,
        message: 'Network unreachable: ${e.message}',
      );
    } on TimeoutException {
      throw ApiException(statusCode: 0, message: 'The request timed out.');
    }
  }

  /// Downloads a binary export (a PDF) as bytes.
  ///
  /// Mirrors [downloadText]: same auth, same timeouts, same exception mapping. Kept
  /// apart so a caller cannot accidentally send a PDF through a UTF-8 decoder.
  Future<Uint8List> downloadBytes(
    String path, {
    Map<String, String?>? query,
  }) async {
    final token = await tokenProvider?.call() ?? _bearerToken;
    final headers = <String, String>{'accept': '*/*'};
    if (token != null && token.isNotEmpty) {
      headers['authorization'] = 'Bearer $token';
    }
    try {
      return await transport.sendBytes(
        ApiRequest(
          method: 'GET',
          url: path,
          baseUrl: baseUrl,
          headers: headers,
          query: buildQuery(query ?? const <String, String?>{}),
        ),
      );
    } on ApiException catch (e) {
      if (e.statusCode == 401) onUnauthorized?.call();
      rethrow;
    } on SocketException catch (e) {
      throw ApiException(
        statusCode: 0,
        message: 'Network unreachable: ${e.message}',
      );
    } on TimeoutException {
      throw ApiException(statusCode: 0, message: 'The request timed out.');
    }
  }

  void close() {
    final t = transport;
    if (t is IoApiTransport) t.close();
  }
}

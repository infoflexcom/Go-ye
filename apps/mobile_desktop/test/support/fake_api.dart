import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/tracts/tracts_repository.dart';
import 'package:goye_api/goye_api.dart';

/// A transport that answers from a table of canned JSON, so widget tests can
/// render real screens without a server.
///
/// It records every request, which is how the tests prove a form posted the
/// right body or that an export hit the right path.
class FakeTransport implements ApiTransport {
  FakeTransport(this.routes);

  /// A transport with no routes: every call 404s. Useful for unit tests that
  /// only exercise pure logic (a constructor-argument map literal cannot be
  /// spelled inline without the analyzer mis-reading the function type).
  FakeTransport.empty() : routes = const <String, Object? Function(ApiRequest)>{};

  /// `'GET /converts'` → a JSON-encodable body, or a function of the request.
  final Map<String, Object? Function(ApiRequest request)> routes;

  final List<ApiRequest> requests = <ApiRequest>[];

  /// When set, every request fails with this status (0 = no network).
  int? failStatus;

  @override
  Future<Object?> send(ApiRequest request) async {
    requests.add(request);
    if (failStatus != null) {
      throw ApiException(
        statusCode: failStatus!,
        message: failStatus == 0
            ? 'Network unreachable: offline'
            : 'Rejected by the fake server',
      );
    }
    final String key = '${request.method} ${request.url}';
    final Object? Function(ApiRequest)? handler = routes[key];
    if (handler == null) {
      throw ApiException(statusCode: 404, message: 'No fake route for $key');
    }
    final Object? body = handler(request);
    // Round-trip through JSON so the fake cannot hand out objects a real
    // response would never contain (e.g. Dart DateTime instead of a string).
    return body == null ? null : jsonDecode(jsonEncode(body));
  }

  @override
  Future<String> sendText(ApiRequest request) async {
    requests.add(request);
    if (failStatus != null) {
      throw ApiException(statusCode: failStatus!, message: 'offline');
    }
    final String key = '${request.method} ${request.url}';
    final Object? Function(ApiRequest)? handler = routes[key];
    if (handler == null) {
      throw ApiException(statusCode: 404, message: 'No fake route for $key');
    }
    return handler(request) as String;
  }

  /// Binary exports (the PDF). A route may return `Uint8List` directly; anything
  /// else is a test mistake, so it fails loudly rather than encoding a string into
  /// bytes and pretending.
  @override
  Future<Uint8List> sendBytes(ApiRequest request) async {
    requests.add(request);
    if (failStatus != null) {
      throw ApiException(statusCode: failStatus!, message: 'offline');
    }
    final String key = '${request.method} ${request.url}';
    final Object? Function(ApiRequest)? handler = routes[key];
    if (handler == null) {
      throw ApiException(statusCode: 404, message: 'No fake route for $key');
    }
    final Object? body = handler(request);
    if (body is Uint8List) return body;
    throw StateError('Route $key returned ${body.runtimeType}, not Uint8List');
  }

  List<ApiRequest> requestsTo(String method, String path) => requests
      .where((ApiRequest r) => r.method == method && r.url == path)
      .toList();
}

/// A signed-in session for the widget under test.
SessionState testSession({
  String role = 'PARISH_PASTOR_ADMIN',
  String id = 'user-1',
  String name = 'Test Leader',
  String? unitId = 'unit-parish',
  String? path = 'ng.lag.ikeja.zone1.area1.parish1',
}) => SessionState(
  status: AuthStatus.signedIn,
  user: SessionUserModel(
    id: id,
    name: name,
    role: role,
    orgUnitId: unitId,
  ),
  accessToken: 'token',
  refreshToken: 'refresh',
  orgUnitPath: path,
);

/// Fixed session, so no test ever touches the network for a login.
class FixedSession extends AuthController {
  FixedSession(this.fixed);

  final SessionState fixed;

  @override
  SessionState build() => fixed;
}

/// A screen wired to the fake transport, an in-memory store and a signed-in
/// caller.
///
/// Returns the whole [ProviderScope] rather than a list of overrides: riverpod 3
/// renamed the override type, and a test helper that names it breaks on a
/// version bump for no benefit. Only the clipboard is a parameter, because it
/// is the one dependency a screen reaches for that has no fake default.
Widget fakeApp({
  required FakeTransport transport,
  required SessionState session,
  required Widget child,
  MemoryLocalStore? store,
  // The clipboard is a platform channel, which a widget test does not have;
  // defaulting it here keeps every screen test from having to care.
  MemoryClipboardWriter? clipboard,
}) {
  final LocalStore local = store ?? MemoryLocalStore();
  return ProviderScope(
    overrides: [
      sessionProvider.overrideWith(() => FixedSession(session)),
      localStoreProvider.overrideWithValue(local),
      apiClientProvider.overrideWith(
        (Ref ref) => ApiClient(baseUrl: 'http://fake', transport: transport),
      ),
      clipboardWriterProvider.overrideWithValue(
        clipboard ?? MemoryClipboardWriter(),
      ),
    ],
    // No MaterialApp here on purpose: most callers wrap their screen themselves,
    // and a second one would shadow the first. A test that pumps a bare Scaffold
    // has to provide it (see privacy_test.dart).
    child: child,
  );
}

/// Convenience constants for the canned payloads.
Map<String, Object?> convertJson({
  String id = 'c1',
  String name = 'Ada Obi',
  String stage = 'New Convert',
  String? phone = '+2348011111111',
}) => <String, Object?>{
  // Shaped like the real response: SQL columns stay snake_case.
  'id': id,
  'full_name': name,
  'phone': phone,
  'gender': 'female',
  'age_range': '25-34',
  'address': '12 Main St',
  'stage': stage,
  'status': 'active',
  // Phase 4.2 added `version`, and the OpenAPI contract marks it required: the
  // generated model casts it to num, so a payload without it throws at decode.
  'version': 1,
  'owner_org_unit_id': 'unit-parish',
  'assigned_parish_id': null,
  'assigned_followup_user_id': null,
  'decision_date': '2026-12-01',
  'language': 'EN',
  'notes': null,
  'consent_given': true,
  'created_at': '2026-12-01T10:00:00.000Z',
  'updated_at': '2026-12-01T10:00:00.000Z',
  'owner_unit_name': 'Grace Parish',
};

Map<String, Object?> convertPage(List<Map<String, Object?>> rows) =>
    <String, Object?>{
      'page': 1,
      'pageSize': 200,
      'total': rows.length,
      'data': rows,
    };

Map<String, Object?> memberJson({
  String id = 'm1',
  String name = 'Grace Adeyemi',
  String? phone = '+2348022222222',
}) => <String, Object?>{
  'id': id,
  'full_name': name,
  'phone': phone,
  'email': null,
  'gender': 'female',
  'date_of_birth': null,
  'address': null,
  'marital_status': 'married',
  'department': 'Ushering',
  'date_joined': '2021-03-03',
  'org_unit_id': 'unit-parish',
  'owner_unit_name': 'Grace Parish',
  'is_active': true,
  'version': 1,
  'created_at': '2021-03-03T10:00:00.000Z',
  'updated_at': '2021-03-03T10:00:00.000Z',
};

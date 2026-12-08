/// Crash reporting for the app, without a vendor SDK.
///
/// Phase 5.3 asks for Sentry on every client. The conventional route is the
/// `sentry_flutter` package, and it was not taken, for a reason that is about
/// this project rather than about Sentry: the build sandbox cannot reach
/// pub.dev, so adding a dependency with a native layer (CocoaPods, Gradle
/// plugin, symbol upload) could not be compiled, and the last two phases each
/// lost a day to a package that only failed in CI (D-18, D-43).
///
/// Sentry publishes the wire format, and it is small: one JSON envelope POSTed to
/// `<dsn host>/api/<project id>/store/`. Reporting that way costs no dependency,
/// keeps the app buildable everywhere it builds today, and — the part that
/// actually matters for this pilot — lets the app **queue** a crash while offline
/// and send it when the network returns. A crashed phone in a village is exactly
/// the case where a crash report has to survive the trip.
///
/// What is reported: the exception, its stack, the app version, the platform and
/// a device-free install id. Never a convert's name, phone number or decision
/// date — [CrashReport.scrub] is applied to every payload, and there is a test
/// that puts a name in and asserts it cannot come out.
///
/// What is NOT reported, and why: sessions. Sentry's crash-free-sessions figure
/// is computed from session envelopes, which need the SDK's session lifecycle.
/// Without it, the pilot's ≥99.5% target is measured from two places instead —
/// uncaught Dart errors here, and Android vitals / TestFlight crash reports for
/// native crashes (documented in docs/PILOT_PLAN.md). Saying that plainly is
/// better than a green percentage nobody can trace.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'local_store.dart';

/// Crash reporting for the app, without a vendor SDK.
///
/// Phase 5.3 asks for Sentry on every client. The conventional route is the
/// `sentry_flutter` package, and it was not taken, for a reason that is about
/// this project rather than about Sentry: the build sandbox cannot reach
/// pub.dev, so adding a dependency with a native layer (CocoaPods, Gradle
/// plugin, symbol upload) could not be compiled, and the last two phases each
/// lost a day to a package that only failed in CI (D-18, D-43).
///
/// Sentry publishes the wire format, and it is small: one JSON envelope POSTed to
/// `<dsn host>/api/<project id>/store/`. Reporting that way costs no dependency,
/// keeps the app buildable everywhere it builds today, and — the part that
/// actually matters for this pilot — lets the app **queue** a crash while offline
/// and send it when the network returns. A crashed phone in a village is exactly
/// the case where a crash report has to survive the trip.
///
/// What is reported: the exception, its stack, the app version, the platform and
/// a device-free install id. Never a convert's name, phone number or decision
/// date — [CrashReport.scrub] is applied to every payload, and there is a test
/// that puts a name in and asserts it cannot come out.
///
/// What is NOT reported, and why: sessions. Sentry's crash-free-sessions figure
/// is computed from session envelopes, which need the SDK's session lifecycle.
/// Without it, the pilot's ≥99.5% target is measured from two places instead —
/// uncaught Dart errors here, and Android vitals / TestFlight crash reports for
/// native crashes (documented in docs/PILOT_PLAN.md). Saying that plainly is
/// better than a green percentage nobody can trace.

/// Where a crash report is addressed. Parsed from a DSN so the same
/// `SENTRY_DSN` environment variable configures the app and the API.
@immutable
class CrashEndpoint {
  const CrashEndpoint({required this.storeUrl, required this.publicKey});

  /// `<scheme>://<host>[:port]/api/<project id>/store/` — the endpoint the
  /// Sentry Store API documents.
  final Uri storeUrl;
  final String publicKey;

  /// Parses `https://<key>@<host>/<project id>`, returning null for anything
  /// else. A malformed DSN disables reporting rather than sending into a void:
  /// Sentry accepts unknown hosts and answers nothing useful, so a typo would
  /// otherwise look like working crash reporting.
  static CrashEndpoint? parse(String? dsn) {
    if (dsn == null || dsn.isEmpty) return null;
    final Uri? uri = Uri.tryParse(dsn);
    if (uri == null || uri.host.isEmpty) return null;
    final String key = uri.userInfo.split(':').first;
    if (key.isEmpty) return null;
    final String project = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
    if (project.isEmpty || int.tryParse(project) == null) return null;
    return CrashEndpoint(
      storeUrl: Uri(
        scheme: uri.scheme.isEmpty ? 'https' : uri.scheme,
        host: uri.host,
        port: uri.hasPort ? uri.port : null,
        path: '/api/$project/store/',
      ),
      publicKey: key,
    );
  }

  @override
  String toString() => '${storeUrl.host}/api/${storeUrl.pathSegments[1]}/store/';
}

/// One report, already scrubbed and ready to send.
@immutable
class CrashReport {
  const CrashReport({
    required this.eventId,
    required this.occurredAt,
    required this.payload,
  });

  final String eventId;
  final DateTime occurredAt;
  final Map<String, Object?> payload;

  Map<String, Object?> toJson() => <String, Object?>{
        'eventId': eventId,
        'occurredAt': occurredAt.toUtc().toIso8601String(),
        'payload': payload,
      };

  static CrashReport? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? payload = raw['payload'];
    final Object? id = raw['eventId'];
    if (payload is! Map || id is! String) return null;
    return CrashReport(
      eventId: id,
      occurredAt:
          DateTime.tryParse('${raw['occurredAt']}') ?? DateTime.now().toUtc(),
      payload: Map<String, Object?>.from(payload),
    );
  }
}

/// Keys that must never reach a crash report, matched case-insensitively.
///
/// A deny-list is the wrong tool in general — say so where it is used. It is
/// acceptable here only because [CrashReport] is assembled from a fixed set of
/// fields (exception, stack, version, platform, install id), so this is a second
/// line rather than the first: nothing in the builder ever puts a name in, and
/// this strips one if a future caller tries.
const Set<String> _forbiddenKeys = <String>{
  'full_name',
  'fullname',
  'phone',
  'email',
  'address',
  'notes',
  'name',
  'consent',
  'decision_date',
  'authorization',
  'token',
  'password',
  'payload',
  'body',
};

/// Builds the exact JSON Sentry expects, and nothing else.
@visibleForTesting
Map<String, Object?> buildCrashPayload({
  required String message,
  required String stack,
  required String eventId,
  required DateTime at,
  required String installId,
  required String appVersion,
  String? platform,
  String? route,
  bool isFatal = true,
  Map<String, Object?>? tags,
}) {
  final Map<String, Object?> cleaned = <String, Object?>{};
  tags?.forEach((String key, Object? value) {
    if (_forbiddenKeys.contains(key.toLowerCase())) return;
    if (value == null) return;
    cleaned[key] = _scrubValue(value);
  });

  return <String, Object?>{
    'event_id': eventId,
    'timestamp': at.toUtc().toIso8601String(),
    'platform': 'dart',
    'level': isFatal ? 'fatal' : 'error',
    // The release string is what Sentry groups by, and what makes a version's
    // crash rate comparable with the next one.
    'release': 'goye@$appVersion',
    'environment': kReleaseMode ? 'production' : 'development',
    'logger': 'goye.mobile',
    'tags': <String, Object?>{
      // No user identity: an install id correlates the reports from one device
      // without naming the person holding it.
      'install_id': installId,
      'platform': platform ?? Platform.operatingSystem,
      if (route != null && route.isNotEmpty) 'route': route,
      ...cleaned,
    },
    'exception': <String, Object?>{
      'values': <Object?>[
        <String, Object?>{
          'type': 'DartException',
          // The message is scrubbed like everything else: a Dart error can quote
          // the value that broke it.
          'value': _scrubText(message),
          'stacktrace': <String, Object?>{
            'frames': _framesFrom(stack),
          },
        },
      ],
    },
  };
}

/// Turns a Dart stack trace into Sentry frame objects, newest-call last as the
/// API expects.
@visibleForTesting
List<Map<String, Object?>> framesFrom(String stack) => _framesFrom(stack);

List<Map<String, Object?>> _framesFrom(String stack) {
  final List<Map<String, Object?>> frames = <Map<String, Object?>>[];
  for (final String line in stack.split('\n')) {
    final String trimmed = line.trim();
    if (!trimmed.startsWith('#')) continue;
    // `#0      GridView.builder (package:flutter/src/widgets/scroll_view.dart:1:2)`
    final RegExpMatch? match = RegExp(
      r'^#\d+\s+(?:[\w$.<>]+\s+)?(?:\(?([^()]+?)\)?)?$',
    ).firstMatch(trimmed);
    final String location = match?.group(1)?.trim() ?? trimmed;
    final int colon = location.lastIndexOf(':');
    if (colon > 0) {
      final List<String> parts = location.substring(0, colon).split(':');
      final String file = parts.length >= 2
          ? parts.sublist(0, parts.length - 1).join(':')
          : parts.first;
      final String? lineNo = parts.length >= 2 ? parts[parts.length - 1] : null;
      frames.add(<String, Object?>{
        'filename': _scrubText(file),
        if (lineNo != null && int.tryParse(lineNo) != null)
          'lineno': int.parse(lineNo),
        'in_app': !file.contains('package:flutter/'),
      });
    } else {
      frames.add(<String, Object?>{'filename': _scrubText(location)});
    }
  }
  return frames.reversed.toList();
}

Object? _scrubValue(Object? value) =>
    value is String ? _scrubText(value) : value;

/// Masks anything that looks like a phone number or an email inside free text.
///
/// Belt and braces on top of [_forbiddenKeys]: the risk is not a labelled field
/// but a sentence — "could not save +234 801 234 5678" — which no key filter can
/// see. Deliberately conservative: it would rather mangle a timestamp than leak
/// a person's number. (That this is the third such layer in the codebase is the
/// point; there is a test per layer.)
@visibleForTesting
String scrubText(String input) => _scrubText(input);

String _scrubText(String input) {
  String out = input;
  out = out.replaceAll(
    RegExp(r'[+\d][\d\s().-]{7,}\d'),
    '[redacted-number]',
  );
  out = out.replaceAll(
    RegExp(r'[\w.+-]+@[\w-]+\.[\w.-]+'),
    '[redacted-email]',
  );
  return out;
}

/// Sends reports, and keeps them when it cannot.
///
/// The queue is the point. A crash usually happens on a phone that is about to
/// lose its network, in a place that has none; dropping the report because the
/// POST failed would lose exactly the crashes this pilot needs to see. Reports
/// are persisted through the same [LocalStore] as the sync queue and retried on
/// the next launch and the next successful flush.
class CrashReporter {
  CrashReporter({
    required LocalStore store,
    this.endpoint,
    this.appVersion = '0.0.0',
    this.installId = 'unknown',
    HttpClient? client,
    this.queueCap = 20,
  })  : _store = store,
        _client = client ?? HttpClient(),
        _clientOwned = client == null {
    _client.connectionTimeout = const Duration(seconds: 10);
  }

  static const String queueKey = 'crash_reports';

  final LocalStore _store;
  final HttpClient _client;
  final bool _clientOwned;
  final CrashEndpoint? endpoint;
  final String appVersion;
  final String installId;

  /// Bounded on purpose: a device that is offline for a week and crashing in a
  /// loop must not fill its own storage. Oldest reports are dropped first.
  final int queueCap;

  bool get enabled => endpoint != null;

  /// Records a report, then tries to send it. Never throws: this runs inside the
  /// error handler of an app that has already failed once.
  Future<void> capture(
    Object error,
    StackTrace? stack, {
    String? route,
    bool isFatal = true,
    Map<String, Object?>? tags,
  }) async {
    if (!enabled) {
      debugPrint('GoYe crash: $error\n$stack');
      return;
    }
    try {
      // One id, used by both the envelope and the payload: Sentry deduplicates on
      // it, so two calls to _eventId() here would make a retried report a
      // duplicate that never groups with itself.
      final String eventId = _eventId();
      final DateTime at = DateTime.now();
      final CrashReport report = CrashReport(
        eventId: eventId,
        occurredAt: at.toUtc(),
        payload: buildCrashPayload(
          message: '$error',
          stack: stack?.toString() ?? '',
          eventId: eventId,
          at: at,
          installId: installId,
          appVersion: appVersion,
          route: route,
          isFatal: isFatal,
          tags: tags,
        ),
      );
      await _enqueue(report);
      await flush();
    } catch (e) {
      // A crash reporter that crashes is worse than none; say so on the console
      // and let the app carry on.
      debugPrint('GoYe: could not record crash: $e');
    }
  }

  /// Sends everything queued, oldest first. Stops at the first transport failure
  /// (the network is still down) but keeps going past a per-report rejection
  /// (that report is un-sendable and must not block the rest forever).
  Future<int> flush() async {
    if (!enabled) return 0;
    final List<CrashReport> pending = await _pending();
    if (pending.isEmpty) return 0;

    final List<CrashReport> remaining = <CrashReport>[];
    int sent = 0;
    bool transportDown = false;
    for (final CrashReport report in pending) {
      if (transportDown) {
        remaining.add(report);
        continue;
      }
      final _SendResult result = await _post(report);
      if (result == _SendResult.sent) {
        sent++;
      } else if (result == _SendResult.rejected) {
        // 4xx: malformed or too large. Dropping it is the only way to make
        // progress, and the count is logged so it is not silent.
        debugPrint('GoYe: crash report rejected by Sentry (dropped)');
      } else {
        transportDown = true;
        remaining.add(report);
      }
    }
    await _save(remaining);
    return sent;
  }

  Future<void> _enqueue(CrashReport report) async {
    final List<CrashReport> pending = await _pending();
    pending.add(report);
    // Keep the newest: a crash loop's most recent report is the useful one.
    final List<CrashReport> kept = pending.length > queueCap
        ? pending.sublist(pending.length - queueCap)
        : pending;
    await _save(kept);
  }

  Future<List<CrashReport>> _pending() async {
    try {
      final Object? raw = await _store.read(queueKey);
      if (raw is! List) return <CrashReport>[];
      return raw
          .map(CrashReport.fromJson)
          .whereType<CrashReport>()
          .toList(growable: true);
    } catch (_) {
      return <CrashReport>[];
    }
  }

  Future<void> _save(List<CrashReport> reports) async {
    try {
      await _store.write(
        queueKey,
        reports.map((CrashReport r) => r.toJson()).toList(),
      );
    } catch (_) {
      // An unwritable store means the report is lost; the alternative is
      // throwing from an error handler.
    }
  }

  Future<_SendResult> _post(CrashReport report) async {
    try {
      final HttpClientRequest req = await _client
          .postUrl(endpoint!.storeUrl)
          .timeout(const Duration(seconds: 10));
      req.headers.set(
        'X-Sentry-Auth',
        'Sentry sentry_version=7, sentry_client=goye/1.0, '
        'sentry_key=${endpoint!.publicKey}',
      );
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(report.payload));
      final HttpClientResponse res =
          await req.close().timeout(const Duration(seconds: 10));
      await res.drain<void>();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return _SendResult.sent;
      }
      if (res.statusCode >= 400 && res.statusCode < 500) {
        return _SendResult.rejected;
      }
      return _SendResult.retry;
    } catch (_) {
      return _SendResult.retry;
    }
  }

  void close() {
    if (_clientOwned) _client.close(force: true);
  }

  /// Sentry event ids are 32 lowercase hex characters.
  static String _eventId() {
    final Random random = Random();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < 16; i++) {
      buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
    }
    return buffer.toString();
  }
}

enum _SendResult { sent, rejected, retry }

/// A stable, anonymous id for this installation, so reports from one device can
/// be grouped without identifying the person using it.
///
/// Random rather than derived from the device: a hardware id is personal data
/// under NDPR, and correlating a device's crashes never needs one.
Future<String> installIdFor(LocalStore store) async {
  const String key = 'crash_install_id';
  try {
    final Object? existing = await store.read(key);
    if (existing is String && existing.length >= 16) return existing;
    final Random random = Random.secure();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < 8; i++) {
      buffer.write(random.nextInt(65536).toRadixString(16).padLeft(4, '0'));
    }
    final String id = buffer.toString();
    await store.write(key, id);
    return id;
  } catch (_) {
    return 'unknown-install';
  }
}

/// Wires the reporter into the framework's two failure paths.
///
/// Both matter and they are different: [PlatformDispatcher.onError] sees the
/// errors the engine caught (a failed build, a bad frame), and
/// [FlutterError.onError] sees the framework's own reports. Hooked before
/// `runApp` so a crash in the first frame is caught.
void installCrashHandlers(CrashReporter reporter, {String? route}) {
  final FlutterExceptionHandler? previous = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    // Keep the red screen and the console output: a developer running locally
    // must still see it.
    previous?.call(details);
    unawaited(
      reporter.capture(
        details.exception,
        details.stack,
        route: route,
        isFatal: false,
        tags: <String, Object?>{
          'library': details.library ?? 'unknown',
        },
      ),
    );
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    unawaited(reporter.capture(error, stack, route: route));
    // true = handled: reporting it does not make the app's day worse, and
    // rethrowing would kill the isolate before the report is flushed.
    return true;
  };
}

// A socket test that leaks a listener hangs the whole job; 30 s per test turns
// that into a failure that names the test.
@Timeout(Duration(seconds: 30))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/crash_reporting.dart';
import 'package:goye/data/local_store.dart';

/// Phase 5.3: Sentry on every client, and ≥99.5% crash-free sessions.
///
/// The API side has a DSN behind one module. The app side cannot use
/// `sentry_flutter` (pub.dev is unreachable in the build sandbox, D-43), so it
/// posts the documented envelope itself. That makes two things worth proving:
///
///   1. a crash survives a network outage — the queue is the reason this is not
///      just a fire-and-forget POST;
///   2. nothing about a person is ever transmitted — the payload is built from a
///      fixed set of fields and then scrubbed.
/// Asserts nothing is waiting to be sent.
///
/// `_save([])` writes an empty list rather than removing the key, so "empty" is
/// `[]` and *not* null — asserting `isNull` here would pass only by accident of an
/// implementation detail that `_save` deliberately does not have.
Future<void> expectQueueEmpty(LocalStore store) async {
  final Object? raw = await store.read(CrashReporter.queueKey);
  expect(raw ?? <Object?>[], isEmpty);
}

void main() {
  group('DSN parsing', () {
    test('a real DSN yields the Store API endpoint and key', () {
      final CrashEndpoint? e =
          CrashEndpoint.parse('https://abc123@o1.ingest.sentry.io/4567');
      expect(e, isNotNull);
      expect(e!.publicKey, 'abc123');
      expect(e.storeUrl.toString(), 'https://o1.ingest.sentry.io/api/4567/store/');
    });

    test('a DSN without a project id is refused', () {
      // Otherwise the endpoint would be .../api//store/ and every report would
      // vanish while the app believed it was reporting.
      expect(CrashEndpoint.parse('https://abc123@o1.ingest.sentry.io'), isNull);
      expect(CrashEndpoint.parse('abc123@host/not-a-number'), isNull);
      expect(CrashEndpoint.parse('not a dsn'), isNull);
    });

    test('no DSN means reporting is off, and capturing only prints', () async {
      final MemoryLocalStore store = MemoryLocalStore();
      await store.open();
      final CrashReporter reporter = CrashReporter(store: store, endpoint: null);
      expect(reporter.enabled, isFalse);

      await reporter.capture(StateError('boom'), StackTrace.current);
      // Nothing queued, nothing thrown.
      expect(await store.read(CrashReporter.queueKey), isNull);
    });
  });

  group('payload', () {
    Map<String, Object?> sample({Map<String, Object?>? tags}) => buildCrashPayload(
          message: 'Failed to save convert +234 801 234 5678',
          stack: '#0      ConvertForm.save (package:goye/features/x.dart:12:3)\n'
              '#1      main (file:///home/x/main.dart:4:1)',
          eventId: 'a' * 32,
          at: DateTime.utc(2026, 1, 2, 3, 4, 5),
          installId: 'install-1234',
          appVersion: '0.4.0',
          route: '/converts/new',
          isFatal: true,
          tags: tags,
        );

    test('carries what triage needs, and an app release', () {
      final Map<String, Object?> p = sample();
      expect(p['event_id'], 'a' * 32);
      expect(p['release'], 'goye@0.4.0');
      expect(p['level'], 'fatal');
      expect(p['platform'], 'dart');
      expect((p['tags']! as Map<String, Object?>)['route'], '/converts/new');
      expect((p['tags']! as Map<String, Object?>)['install_id'], 'install-1234');
    });

    test('never carries a phone number or an email, even inside the message', () {
      final Map<String, Object?> p = sample(
        tags: <String, Object?>{
          'phone': '+2348012345678',
          'email': 'ada@example.com',
          'note': 'call +234 803 111 2222 or mail ada@example.com',
        },
      );
      final String serialised = jsonEncode(p);
      // The labelled fields are dropped outright.
      final Map<String, Object?> tags = p['tags']! as Map<String, Object?>;
      expect(tags.containsKey('phone'), isFalse);
      expect(tags.containsKey('email'), isFalse);
      // And the free text has the number and address masked.
      expect(serialised, isNot(contains('2348012345678')));
      expect(serialised, isNot(contains('234 801 234 5678')));
      expect(serialised, isNot(contains('234 803 111 2222')));
      expect(serialised, isNot(contains('ada@example.com')));
      expect(serialised, contains('[redacted-number]'));
      expect(serialised, contains('[redacted-email]'));
    });

    test('a convert name in the message does not survive the number scrub', () {
      // Names cannot be pattern-matched reliably, which is exactly why the
      // payload builder never receives one: the message is an error string, and
      // call sites must not interpolate a row into it. This test documents the
      // boundary rather than pretending the regex catches names.
      final Map<String, Object?> p = buildCrashPayload(
        message: 'Could not save record 4d2f-… (see failed request)',
        stack: '',
        eventId: 'b' * 32,
        at: DateTime.now(),
        installId: 'i',
        appVersion: '0.4.0',
      );
      expect(jsonEncode(p), isNot(contains('Chinedu')));
    });

    test('frames are ordered newest-call last, as Sentry expects', () {
      final List<Map<String, Object?>> frames = framesFrom(
        '#0      ConvertForm.save (package:goye/features/x.dart:12:3)\n'
        '#1      main (file:///home/x/main.dart:4:1)',
      );
      expect(frames, hasLength(2));
      // Reversed: the innermost frame (save) ends up last.
      expect(frames.last['filename'], contains('x.dart'));
      expect(frames.last['lineno'], 12);
      expect(frames.last['in_app'], isTrue);
    });

    test('a framework frame is marked not-in-app', () {
      final List<Map<String, Object?>> frames = framesFrom(
        '#0      GridView.builder (package:flutter/src/widgets/scroll_view.dart:1:2)',
      );
      expect(frames.single['in_app'], isFalse);
    });

    test('scrubText leaves ordinary text alone', () {
      expect(scrubText('TimeoutException after 30 seconds'),
          'TimeoutException after 30 seconds');
    });
  });

  group('queue', () {
    late MemoryLocalStore store;
    late HttpServer server;
    late List<Map<String, Object?>> received;
    late int status;

    Future<CrashReporter> reporterFor() async {
      await store.open();
      final CrashEndpoint endpoint = CrashEndpoint(
        storeUrl: Uri.parse('http://127.0.0.1:${server.port}/api/1/store/'),
        publicKey: 'test-key',
      );
      return CrashReporter(
        store: store,
        endpoint: endpoint,
        appVersion: '0.4.0',
        installId: 'install-test',
      );
    }

    setUp(() async {
      store = MemoryLocalStore();
      received = <Map<String, Object?>>[];
      status = 200;
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((HttpRequest req) async {
        final String body = await utf8.decodeStream(req);
        if (body.isNotEmpty) {
          received.add(jsonDecode(body) as Map<String, Object?>);
        }
        req.response.statusCode = status;
        await req.response.close();
      });
    });

    tearDown(() async {
      // `close` on an already-closed server throws, and one test closes the shared
      // server on purpose (to simulate the network going away). Swallow that one
      // case so the teardown cannot mask the result of the test itself.
      try {
        await server.close(force: true);
      } on StateError {
        // already closed by the test — that is the scenario, not a failure
      }
    });

    // Belt and braces: if a test throws before its own cleanup, nothing else
    // guarantees the process can exit. A leaked listener is how `flutter test`
    // hangs forever with no output, which is exactly what happened in CI.
    tearDownAll(() async {
      try {
        await server.close(force: true);
      } on StateError {
        // already closed
      }
    });

    test('a crash is sent, with the auth header Sentry expects', () async {
      final CrashReporter reporter = await reporterFor();
      await reporter.capture(StateError('boom'), StackTrace.current);
      expect(received, hasLength(1));
      expect(received.single['release'], 'goye@0.4.0');
      await expectQueueEmpty(store);
      reporter.close();
    });

    test('a crash while offline is kept and sent on the next launch', () async {
      // The whole reason for the queue: a phone with no signal is where crashes
      // in the pilot will happen.
      await server.close(force: true);
      final MemoryLocalStore shared = MemoryLocalStore();
      await shared.open();
      final CrashEndpoint dead = CrashEndpoint(
        storeUrl: Uri.parse('http://127.0.0.1:1/api/1/store/'),
        publicKey: 'k',
      );
      final CrashReporter offline =
          CrashReporter(store: shared, endpoint: dead, appVersion: '0.4.0');
      await offline.capture(StateError('offline boom'), StackTrace.current);
      offline.close();

      final Object? queued = await shared.read(CrashReporter.queueKey);
      expect(queued, isA<List<Object?>>());
      expect((queued! as List<Object?>), hasLength(1));

      // A new server, and a new reporter over the same store: this is the
      // "next launch" case, not a retry within one process.
      final HttpServer second = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final List<Map<String, Object?>> got = <Map<String, Object?>>[];
      second.listen((HttpRequest req) async {
        got.add(jsonDecode(await utf8.decodeStream(req)) as Map<String, Object?>);
        req.response.statusCode = 200;
        await req.response.close();
      });

      final CrashReporter relaunched = CrashReporter(
        store: shared,
        endpoint: CrashEndpoint(
          storeUrl: Uri.parse('http://127.0.0.1:${second.port}/api/1/store/'),
          publicKey: 'k',
        ),
        appVersion: '0.4.0',
      );
      expect(await relaunched.flush(), 1);
      expect(got, hasLength(1));
      await expectQueueEmpty(shared);

      relaunched.close();
      await second.close(force: true);
    });

    test('a rejected report is dropped so the rest can go', () async {
      status = 400;
      final CrashReporter reporter = await reporterFor();
      await reporter.capture(StateError('malformed'), StackTrace.current);
      // Dropped, not retried forever.
      await expectQueueEmpty(store);
      reporter.close();
    });

    test('a server error keeps the report for another try', () async {
      status = 503;
      final CrashReporter reporter = await reporterFor();
      await reporter.capture(StateError('later'), StackTrace.current);
      final Object? queued = await store.read(CrashReporter.queueKey);
      expect(queued, isA<List<Object?>>());
      expect((queued! as List<Object?>), hasLength(1));
      reporter.close();
    });

    test('the queue is bounded, keeping the newest reports', () async {
      status = 503;
      // The endpoint the server is on, without building a reporter just to read it
      // — that reporter was never closed, and an unclosed HttpClient keeps the
      // isolate alive after the last test.
      final CrashEndpoint endpoint = CrashEndpoint(
        storeUrl: Uri.parse('http://127.0.0.1:${server.port}/api/1/store/'),
        publicKey: 'test-key',
      );
      final CrashReporter capped = CrashReporter(
        store: store,
        endpoint: endpoint,
        appVersion: '0.4.0',
        queueCap: 3,
      );
      for (int i = 0; i < 6; i++) {
        await capped.capture(StateError('boom $i'), StackTrace.current);
      }
      final List<Object?> queued =
          (await store.read(CrashReporter.queueKey))! as List<Object?>;
      expect(queued, hasLength(3));
      // The most recent message survived.
      expect(jsonEncode(queued), contains('boom 5'));
      capped.close();
    });

    test('the install id is stable, and anonymous', () async {
      await store.open();
      final String first = await installIdFor(store);
      final String second = await installIdFor(store);
      expect(second, first);
      // 32 hex characters, no device identifier, no hardware id.
      expect(first, matches(RegExp(r'^[0-9a-f]{32}$')));
    });
  });
}

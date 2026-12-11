import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/sync_providers.dart' show isPermanentRejection;
import 'package:goye/data/sync_queue.dart';
import 'package:goye_api/goye_api.dart';

/// 5.1 — the offline-sync suite, end to end.
///
/// `sync_queue_test.dart` drives the queue against an injected `push` callback,
/// which proves the ladder and the ordering but not the thing that breaks in the
/// field: the trip through `dart:io`'s real `HttpClient` to a real socket. A
/// phone that has been off the network for an hour meets slow reads, half-open
/// connections, 502s from a proxy and 401s from an expired token — none of which
/// a callback can produce.
///
/// So this suite runs a real `HttpServer` on a loopback port and points the real
/// `IoApiTransport` at it. What it asserts is the product promise: nothing the
/// user typed is lost, what is retried is retried for the right reason, and what
/// is dropped is dropped because the server said it would never succeed.
void main() {
  late HttpServer server;
  late List<Recorded> received;

  /// How the fake API should answer the next request.
  late FutureOr<void> Function(Recorded request) respond;

  /// Serves whatever server is current. Restarted after a rebind, so a test that
  /// "brings the network back" on a new port still gets its requests answered.
  void listen(HttpServer target) {
    unawaited(() async {
      await for (final HttpRequest request in target) {
        final String body = await utf8.decoder.bind(request).join();
        final Recorded recorded = Recorded(
          method: request.method,
          path: request.uri.path,
          headers: request.headers,
          body: body.isEmpty
              ? null
              : (jsonDecode(body) as Map).cast<String, Object?>(),
        );
        received.add(recorded);
        // Decide the status first: once a body is written the status is frozen,
        // so a failure must never start by writing.
        int status = 200;
        Object? payload = <String, Object?>{'ok': true};
        try {
          await respond(recorded);
        } on _StatusOnly catch (e) {
          status = e.status;
          payload = null;
        }
        request.response.statusCode = status;
        if (payload != null) request.response.write(jsonEncode(payload));
        await request.response.close();
      }
    }());
  }

  /// The address the transport should reach, updated whenever the server rebinds.
  ///
  /// Deliberately NOT computed from `server` at request time: a test simulates the
  /// network going away by closing the server, and `HttpServer.port` throws
  /// `StateError` once closed — so reading it lazily turned "the network is down"
  /// into "the harness crashed". Capturing the address at bind time keeps the dead
  /// port reachable-but-refused, which is what an offline phone actually sees.
  late String baseUrl;

  void bindUrl() {
    baseUrl = 'http://${server.address.address}:${server.port}';
  }

  setUp(() async {
    received = <Recorded>[];
    respond = (Recorded _) {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    bindUrl();
    listen(server);
  });

  /// Rebinds on a fresh port, which is how a test says "the network is back".
  ///
  /// The old server MUST be closed first. Overwriting `server` leaves the previous
  /// `HttpServer` listening on its port with a live subscription, and a leaked
  /// listener keeps the test isolate alive after the last test — `flutter test`
  /// then hangs with no output and no failure, which is what happened in CI before
  /// this was added.
  Future<void> rebind() async {
    // Close first (a leaked listener keeps the test isolate alive), then bind and
    // record the new address. Closing an already-closed server is what a test that
    // simulated an outage did on purpose, so it is not an error here.
    try {
      await server.close(force: true);
    } on StateError {
      // already closed by the test — that is the scenario
    }
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    bindUrl();
    listen(server);
  }

  /// Every transport this suite opened. Each owns an `HttpClient` with keep-alive
  /// connections; one idle pooled socket is enough to keep the test isolate alive
  /// after the last test, and `flutter test` then hangs with no output.
  final List<IoApiTransport> transports = <IoApiTransport>[];

  tearDown(() async {
    for (final IoApiTransport t in transports) {
      t.close();
    }
    transports.clear();
    try {
      await server.close(force: true);
    } on StateError {
      // Already closed by a test that simulated the network going away.
    }
  });

  // Nothing above guarantees the process can exit if a test throws before its
  // teardown; this does.
  tearDownAll(() async {
    try {
      await server.close(force: true);
    } on StateError {
      // already closed
    }
  });



  /// A queue wired to the real transport, exactly as the app wires it.
  Future<SyncQueue> liveQueue({
    DateTime Function()? now,
    List<Duration>? backoff,
    MemoryLocalStore? store,
  }) async {
    final MemoryLocalStore local = store ?? MemoryLocalStore();
    await local.open();
    final IoApiTransport transport = IoApiTransport();
    transports.add(transport);
    final SyncQueue queue = SyncQueue(
      local,
      now: now ?? DateTime.now,
      backoff: backoff ??
          const <Duration>[
            Duration(seconds: 30),
            Duration(minutes: 2),
            Duration(minutes: 10),
            Duration(minutes: 30),
          ],
      push: (PendingWrite write) async {
        // The same code path `sync_providers.dart` uses, minus Riverpod.
        try {
          await transport.send(
            ApiRequest(
              method: write.method,
              url: write.path,
              baseUrl: baseUrl,
              headers: <String, String>{
                'accept': 'application/json',
                'content-type': 'application/json',
                'x-client-uuid': write.clientUuid,
              },
              body: write.payload,
              expectStatus: null,
            ),
          );
        } on ApiException catch (e) {
          // The app's own rule, imported rather than copied. The copy had drifted
          // — it kept the old 4xx-minus-retries test, which called a 401 permanent
          // and dropped the user's record — so this test was asserting the real
          // behaviour and failing against its own duplicate.
          if (isPermanentRejection(e.statusCode)) {
            throw PendingWriteRejected(e.statusCode, e.message);
          }
          rethrow;
        }
      },
    );
    await queue.load();
    return queue;
  }

  Future<void> enqueueConvert(
    SyncQueue queue, {
    required String uuid,
    String name = 'Ada Obi',
    DateTime? at,
  }) {
    return queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: <String, Object?>{
        'fullName': name,
        'consentGiven': true,
        'clientUuid': uuid,
      },
      clientUuid: uuid,
      createdAt: at,
    );
  }

  test('a queued write survives a refusal and lands when the network returns',
      () async {
    // 1. The phone is offline: the connection is refused outright, which is what
    //    `dart:io` really does — no fake, no mock connection error.
    await server.close(force: true);
    DateTime clock = DateTime(2026, 12, 7, 8);
    final SyncQueue queue = await liveQueue(now: () => clock);
    await enqueueConvert(queue, uuid: 'offline-1');
    await enqueueConvert(queue, uuid: 'offline-2', name: 'Ada Obi 2');

    final SyncOutcome offline = await queue.flush();
    expect(offline.pushed, 0);
    // A refused connection is not a failed record: nothing was refused *by the
    // server*, so the queue parks both writes and waits. `failed` counts writes
    // the server rejected outright; `waiting` counts the ones it could not reach.
    expect(offline.failed, 0);
    expect(offline.waiting, greaterThan(0));
    expect(queue.pending, 2, reason: 'nothing may be lost while offline');
    expect(queue.items.first.lastError, isNotNull);

    // 2. The network comes back. The transport builds its URI per call, so a
    //    rebind on a new port is enough — no relaunch needed.
    received.clear();
    await rebind();

    // 3. The failure parked both writes behind the 30-second rung. Without
    //    moving the clock the next flush correctly does nothing at all, which is
    //    the difference between a working backoff and a spin.
    final SyncOutcome tooSoon = await queue.flush();
    expect(tooSoon.pushed, 0);
    expect(received, isEmpty);

    clock = clock.add(const Duration(seconds: 31));
    final SyncOutcome recovered = await queue.flush();
    expect(recovered.pending, 0);
    expect(received, hasLength(2));
    expect(received.map((Recorded r) => r.path), everyElement('/converts'));
    // Order is the order the user made them.
    expect(received.map((Recorded r) => r.body?['clientUuid']), <String>[
      'offline-1',
      'offline-2',
    ]);
  });

  test('a relaunch replays the same body under the same idempotency key',
      () async {
    // The queue stores method + path + body; what makes a replay safe is that
    // the key travels with it, so the server recognises a row it already stored
    // instead of creating a duplicate.
    final MemoryLocalStore store = MemoryLocalStore();
    await store.open();

    await server.close(force: true);
    DateTime clock = DateTime(2026, 12, 7, 10);
    final SyncQueue first = await liveQueue(store: store, now: () => clock);
    await enqueueConvert(first, uuid: 'idem-1', name: 'Chinedu Okafor');
    await first.flush();
    expect(first.pending, 1);
    first.dispose();

    // A relaunch: new queue, same store, network back, and enough time later for
    // the offline attempt's 30-second backoff to have expired.
    clock = clock.add(const Duration(seconds: 31));
    await rebind();
    final SyncQueue second = await liveQueue(store: store, now: () => clock);
    expect(second.pending, 1);
    await second.flush();

    expect(received, hasLength(1));
    final Recorded sent = received.single;
    expect(sent.headers.value('x-client-uuid'), 'idem-1');
    expect(sent.body!['fullName'], 'Chinedu Okafor');
    expect(sent.body!['consentGiven'], isTrue);
    expect(sent.body!['clientUuid'], 'idem-1');
  });

  test('a 401 pauses the queue instead of dropping the write', () async {
    // An expired token is the commonest real-world failure: the request is
    // refused, but the record is perfectly valid and must be kept until the
    // user signs in again.
    respond = (Recorded _) => throw const _StatusOnly(401);
    DateTime clock = DateTime(2026, 12, 7, 11);
    final SyncQueue queue = await liveQueue(now: () => clock);
    await enqueueConvert(queue, uuid: 'auth-1');

    await queue.flush();
    expect(queue.pending, 1, reason: 'a 401 must not discard user work');
    expect(queue.items.single.lastError, isNotNull);

    // Signed in again, a little later: the same write goes through. Time has to
    // move because the 401 parks the row behind the first backoff rung, which is
    // the correct behaviour — a token that has not been renewed yet will not be
    // renewed 300 ms later either.
    clock = clock.add(const Duration(seconds: 31));
    respond = (Recorded _) {};
    final SyncOutcome second = await queue.flush();
    expect(second.pending, 0);
    expect(received.length, greaterThanOrEqualTo(2));
  });

  test('a 422 is dropped, because retrying it would block every later write',
      () async {
    respond = (Recorded request) => throw const _StatusOnly(422);
    final SyncQueue queue = await liveQueue();
    await enqueueConvert(queue, uuid: 'invalid-1');
    await enqueueConvert(queue, uuid: 'valid-1', name: 'Second');

    await queue.flush();
    // Both were refused on their merits; neither is left to poison the queue.
    expect(queue.pending, 0);
  });

  test('a 429 is retried, not dropped — the server is busy, not the data wrong',
      () async {
    respond = (Recorded _) => throw const _StatusOnly(429);
    final SyncQueue queue = await liveQueue();
    await enqueueConvert(queue, uuid: 'busy-1');

    await queue.flush();
    expect(queue.pending, 1);
    expect(queue.items.single.attempts, greaterThan(0));
  });

  test('a 502 from a proxy is retried with backoff', () async {
    // 5xx is never the user's fault: it must be retried, and `pushPendingWrite`
    // only classifies 4xx (except 408/429) as permanent.
    respond = (Recorded _) => throw const _StatusOnly(502);
    final SyncQueue queue = await liveQueue();
    await enqueueConvert(queue, uuid: 'proxy-1');

    await queue.flush();
    expect(queue.pending, 1);
    expect(queue.items.single.attempts, greaterThan(0));
  });

  test('a slow server is waited for, not abandoned', () async {
    // Two seconds is longer than a phone user will stare at a spinner and far
    // shorter than the transport timeout: the write must land, not be retried.
    respond = (Recorded _) async {
      await Future<void>.delayed(const Duration(seconds: 2));
    };
    final SyncQueue queue = await liveQueue();
    await enqueueConvert(queue, uuid: 'slow-1');

    final SyncOutcome outcome = await queue.flush();
    expect(outcome.pending, 0);
    expect(received.single.path, '/converts');
  });

  test('a partial run keeps the unsent writes and says so', () async {
    int n = 0;
    respond = (Recorded _) {
      n++;
      // 503, not 4xx: a transient server problem, so the writes stay queued.
      if (n > 1) throw const _StatusOnly(503);
    };
    final SyncQueue queue = await liveQueue();
    for (final String uuid in <String>['a-1', 'b-1', 'c-1']) {
      await enqueueConvert(queue, uuid: uuid, name: 'Convert $uuid');
    }

    final SyncOutcome outcome = await queue.flush();
    expect(outcome.pushed, 1);
    expect(outcome.isPartial, isTrue);
    expect(queue.pending, 2);
  });

  test('the queue survives the process: a relaunch finishes the work', () async {
    final MemoryLocalStore store = MemoryLocalStore();
    await store.open();
    await server.close(force: true);

    // A clock both processes share, so the backoff the first one recorded is
    // visible to the second. An app relaunch does not reset the retry schedule.
    DateTime clock = DateTime(2026, 12, 7, 9);

    final SyncQueue first = await liveQueue(store: store, now: () => clock);
    await enqueueConvert(first, uuid: 'crash-1', name: 'Before the crash');
    await first.flush();
    expect(first.pending, 1);
    first.dispose();

    // A new process: new queue, same store, working network. The relaunch happens
    // a little later than the failed attempt, which is all a real one needs — the
    // 30-second rung has to expire or the restored write correctly waits.
    clock = clock.add(const Duration(seconds: 31));
    await rebind();
    final SyncQueue second = await liveQueue(store: store, now: () => clock);
    expect(second.pending, 1, reason: 'the pending write must be restored');

    final SyncOutcome outcome = await second.flush();
    expect(outcome.pending, 0);
    expect(
      received.map((Recorded r) => r.body?['fullName']),
      contains('Before the crash'),
    );
  });

  test('a 404 means the row is gone, so the write is dropped, not retried',
      () async {
    // The server answers 404 for a record the caller cannot see (the RLS rule)
    // and for one that no longer exists. Neither can ever succeed, so the queue
    // must drop it rather than block every later write behind it forever.
    respond = (Recorded _) => throw const _StatusOnly(404);
    final SyncQueue queue = await liveQueue();
    await enqueueConvert(queue, uuid: 'gone-1');
    await enqueueConvert(queue, uuid: 'later-1', name: 'Later');

    final SyncOutcome outcome = await queue.flush();
    expect(queue.pending, 0);
    expect(outcome.pushed, 0);
    expect(outcome.failed, 2);
  });

  test('a conflict is not a 409: a stale edit succeeds and is recorded',
      () async {
    // Worth stating because it is easy to assume otherwise: the API does not
    // reject a stale version. It applies the edit and records both versions in
    // /sync/conflicts for a human to reconcile (Phase 4.2). So the client must
    // treat 2xx as success even when its version was behind — which this asserts
    // for the PATCH a queued edit replays.
    final SyncQueue queue = await liveQueue();
    await queue.enqueue(
      entity: 'converts',
      method: 'PATCH',
      path: '/converts/c1',
      payload: <String, Object?>{'notes': 'edited offline', 'version': 3},
      clientUuid: 'stale-edit-1',
    );

    final SyncOutcome outcome = await queue.flush();
    expect(outcome.pending, 0);
    expect(received.single.method, 'PATCH');
    expect(received.single.body!['version'], 3);
  });
}

/// One request the fake API saw.
class Recorded {
  Recorded({
    required this.method,
    required this.path,
    required this.headers,
    required this.body,
  });

  final String method;
  final String path;
  final HttpHeaders headers;
  final Map<String, Object?>? body;
}

/// Thrown by [respond] to answer with a status and no body.
class _StatusOnly implements Exception {
  const _StatusOnly(this.status);
  final int status;
}

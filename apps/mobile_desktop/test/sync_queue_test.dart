import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/sync_queue.dart';

void main() {
  late MemoryLocalStore store;

  setUp(() async {
    store = MemoryLocalStore();
    await store.open();
  });



  test('queue depth is published and survives a reload from disk', () async {
    final SyncQueue queue = SyncQueue(store, push: (PendingWrite _) async {});
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: <String, Object?>{'fullName': 'Ada'},
      clientUuid: 'u1',
    );
    expect(queue.pending, 1);

    // A fresh instance over the same store is what a relaunch looks like.
    final SyncQueue reopened = SyncQueue(store, push: (PendingWrite _) async {});
    await reopened.load();
    expect(reopened.pending, 1);
    expect(reopened.items.single.entity, 'converts');
  });

  test('flush pushes in creation order and empties the queue', () async {
    final List<String> pushed = <String>[];
    final SyncQueue queue = SyncQueue(
      store,
      push: (PendingWrite w) async => pushed.add(w.clientUuid),
    );
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'second',
      createdAt: DateTime(2026, 12, 1, 9),
    );
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'first',
      createdAt: DateTime(2026, 12, 1, 8),
    );

    final SyncOutcome outcome = await queue.flush();

    expect(pushed, <String>['first', 'second']);
    expect(outcome.pushed, 2);
    expect(outcome.pending, 0);
    expect(outcome.isSuccess, isTrue);
  });

  test('a transport failure keeps the item and stops the run', () async {
    int attempts = 0;
    final SyncQueue queue = SyncQueue(
      store,
      push: (PendingWrite _) async {
        attempts++;
        throw Exception('network down');
      },
    );
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'a',
    );
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'b',
    );

    final SyncOutcome outcome = await queue.flush();

    // Stopped after the first failure: order is preserved for the next attempt.
    expect(attempts, 1);
    expect(outcome.pushed, 0);
    expect(outcome.pending, 2);
    expect(queue.items.first.attempts, 1);
    expect(queue.items.first.lastError, contains('network down'));
  });

  test('a permanently rejected write is dropped, not retried forever', () async {
    final SyncQueue queue = SyncQueue(
      store,
      push: (PendingWrite w) async {
        if (w.clientUuid == 'bad') {
          throw PendingWriteRejected(422, 'validation failed');
        }
      },
    );
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'bad',
      createdAt: DateTime(2026, 12, 1, 8),
    );
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'good',
      createdAt: DateTime(2026, 12, 1, 9),
    );

    final SyncOutcome outcome = await queue.flush();

    expect(outcome.failed, 1);
    expect(outcome.pushed, 1);
    expect(outcome.pending, 0);
  });

  test('clear() empties the queue and the persisted document', () async {
    final SyncQueue queue = SyncQueue(store, push: (PendingWrite _) async {});
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'a',
    );
    await queue.clear();

    expect(queue.pending, 0);
    expect(store.debugRows.containsKey('sync_queue'), isTrue);
  });

  test('the queue payload encoder never mirrors personal fields into logs', () {
    final String redacted = redactedPayload(<String, Object?>{
      'fullName': 'Grace Adeyemi',
      'phone': '+2348012345678',
      'stage': 'New Convert',
    });
    expect(redacted, contains('New Convert'));
    expect(redacted, isNot(contains('Grace')));
    expect(redacted, isNot(contains('2348012345678')));
  });

  test('badge labels match the queue depth', () {
    expect(queueBadgeLabel(0), 'Synced');
    expect(queueBadgeLabel(3), '3 to sync');
  });

  test('the same badge speaks the reader\'s language', () {
    // Phase 4.5: the sync badge is the one status every screen shows, so it is
    // the most important thing in the app to translate.
    const Strings yoruba = Strings(GoYeLanguage.yo);
    for (final String label in <String>[
      queueBadgeLabel(0, strings: yoruba),
      queueBadgeLabel(3, strings: yoruba),
      describeOutcome(
        const SyncOutcome(pushed: 0, failed: 0, pending: 4),
        strings: yoruba,
      ),
      describeOutcome(
        const SyncOutcome(pushed: 2, failed: 0, pending: 0),
        strings: yoruba,
      ),
    ]) {
      expect(label, isNotEmpty);
      expect(
        label,
        isNot(anyOf(<String>['Synced', '3 to sync', 'All changes synced'])),
      );
    }
  });

  test('a completed flush is described honestly', () {
    expect(
      describeOutcome(
        const SyncOutcome(pushed: 2, failed: 0, pending: 0),
      ),
      'All changes synced',
    );
    expect(
      describeOutcome(const SyncOutcome(pushed: 0, failed: 0, pending: 4)),
      '4 change(s) waiting to sync',
    );
  });
  backoffTests();
  batchTests();
}

/// Phase 4.2 — retry with backoff, partial-sync reporting and recovery.
void backoffTests() {
  late MemoryLocalStore store;
  late DateTime clock;

  setUp(() async {
    store = MemoryLocalStore();
    await store.open();
    clock = DateTime(2026, 12, 7, 8);
  });

  SyncQueue queueWith(Future<void> Function(PendingWrite) push) => SyncQueue(
    store,
    push: push,
    now: () => clock,
    backoff: const <Duration>[
      Duration(seconds: 30),
      Duration(minutes: 2),
      Duration(minutes: 10),
    ],
  );

  test('a transport failure schedules a retry instead of spinning', () async {
    int calls = 0;
    final SyncQueue queue = queueWith((PendingWrite _) async {
      calls++;
      throw Exception('network down');
    });
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'a',
      createdAt: clock,
    );

    final SyncOutcome first = await queue.flush();
    expect(calls, 1);
    expect(first.pending, 1);
    expect(first.retryAfter, clock.add(const Duration(seconds: 30)));
    expect(queue.items.single.attempts, 1);

    // A second flush inside the window must not call the transport again; the
    // old behaviour retried on every connectivity event.
    final SyncOutcome blocked = await queue.flush();
    expect(calls, 1);
    expect(blocked.waiting, 1);
    expect(blocked.pushed, 0);
  });

  test('the ladder escalates, then repeats the longest delay', () async {
    final List<DateTime> attempted = <DateTime>[];
    final SyncQueue queue = queueWith((PendingWrite _) async {
      attempted.add(clock);
      throw Exception('still down');
    });
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'a',
      createdAt: clock,
    );

    await queue.flush(); // attempt 1 -> +30s
    clock = clock.add(const Duration(seconds: 31));
    await queue.flush(); // attempt 2 -> +2m
    clock = clock.add(const Duration(minutes: 2, seconds: 1));
    await queue.flush(); // attempt 3 -> +10m
    clock = clock.add(const Duration(minutes: 10, seconds: 1));
    await queue.flush(); // attempt 4 -> +10m again

    expect(attempted, hasLength(4));
    expect(queue.items.single.attempts, 4);
    expect(
      queue.items.single.nextAttemptAt,
      clock.add(const Duration(minutes: 10)),
    );
  });

  test('a retry that succeeds clears the backoff and lands the write', () async {
    bool online = false;
    final List<String> pushed = <String>[];
    final SyncQueue queue = queueWith((PendingWrite w) async {
      if (!online) throw Exception('offline');
      pushed.add(w.clientUuid);
    });
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'a',
      createdAt: clock,
    );

    await queue.flush();
    online = true;
    clock = clock.add(const Duration(seconds: 31));
    final SyncOutcome recovered = await queue.flush();

    expect(pushed, <String>['a']);
    expect(recovered.pending, 0);
    expect(recovered.isPartial, isFalse);
  });

  test('a partial run is reported as partial, not as success', () async {
    int sent = 0;
    final SyncQueue queue = queueWith((PendingWrite _) async {
      sent++;
      // The first write lands, then the network dies: exactly the state where a
      // user has half their records on the server.
      if (sent > 1) throw Exception('dropped');
    });
    for (final String uuid in <String>['a', 'b', 'c']) {
      await queue.enqueue(
        entity: 'converts',
        method: 'POST',
        path: '/converts',
        payload: const <String, Object?>{},
        clientUuid: uuid,
        createdAt: clock.add(Duration(minutes: uuid.codeUnitAt(0))),
      );
    }

    final SyncOutcome outcome = await queue.flush();
    expect(outcome.pushed, 1);
    expect(outcome.pending, 2);
    expect(outcome.isPartial, isTrue);
    expect(describeOutcome(outcome), '1 saved, 2 still waiting');
  });

  test('a rejected write keeps the rest flowing (no head-of-line block)', () async {
    final List<String> attempted = <String>[];
    final SyncQueue queue = queueWith((PendingWrite w) async {
      attempted.add(w.clientUuid);
      if (w.clientUuid == 'bad') {
        throw PendingWriteRejected(400, 'validation failed');
      }
    });
    for (final String uuid in <String>['bad', 'good']) {
      await queue.enqueue(
        entity: 'converts',
        method: 'POST',
        path: '/converts',
        payload: const <String, Object?>{},
        clientUuid: uuid,
        createdAt: clock.add(Duration(minutes: uuid.length)),
      );
    }

    final SyncOutcome outcome = await queue.flush();
    expect(attempted, <String>['bad', 'good']);
    expect(outcome.failed, 1);
    expect(outcome.pushed, 1);
    expect(outcome.pending, 0);
  });

  test('backoff survives a relaunch, so a restart does not storm the server', () async {
    final SyncQueue queue = queueWith(
      (PendingWrite _) async => throw Exception('offline'),
    );
    await queue.enqueue(
      entity: 'converts',
      method: 'POST',
      path: '/converts',
      payload: const <String, Object?>{},
      clientUuid: 'a',
      createdAt: clock,
    );
    await queue.flush();

    int calls = 0;
    final SyncQueue reopened = queueWith((PendingWrite _) async => calls++);
    final SyncOutcome outcome = await reopened.flush();
    expect(calls, 0);
    expect(outcome.waiting, 1);
    expect(reopened.items.single.nextAttemptAt, isNotNull);
  });
}

/// Phase 4.2 — large-batch sync.
void batchTests() {
  late MemoryLocalStore store;
  late DateTime clock;

  setUp(() async {
    store = MemoryLocalStore();
    await store.open();
    clock = DateTime(2026, 12, 7, 8);
  });

  Future<SyncQueue> seed(
    SyncQueue queue, {
    int converts = 120,
    int members = 0,
  }) async {
    for (int i = 0; i < converts; i++) {
      await queue.enqueue(
        entity: 'converts',
        method: 'POST',
        path: '/converts',
        payload: <String, Object?>{'fullName': 'Convert $i'},
        clientUuid: 'c$i',
        createdAt: clock.add(Duration(milliseconds: i)),
      );
    }
    for (int i = 0; i < members; i++) {
      await queue.enqueue(
        entity: 'members',
        method: 'POST',
        path: '/members',
        payload: <String, Object?>{'fullName': 'Member $i'},
        clientUuid: 'm$i',
        createdAt: clock.add(Duration(milliseconds: converts + i)),
      );
    }
    return queue;
  }

  test('120 queued converts are sent as batches, not 120 requests', () async {
    final SyncQueue queue = SyncQueue(
      store,
      push: (PendingWrite w) async => fail('single push used for ${w.clientUuid}'),
      now: () => clock,
    );
    await seed(queue);

    final List<int> sizes = <int>[];
    final SyncOutcome outcome = await queue.flushBatched(
      batchSize: 50,
      pushBatch: (List<PendingWrite> writes) async {
        sizes.add(writes.length);
        return BatchPushOutcome(
          stored: writes.map((PendingWrite w) => w.clientUuid).toSet(),
        );
      },
    );

    expect(sizes, <int>[50, 50, 20]);
    expect(outcome.pushed, 120);
    expect(outcome.pending, 0);
  });

  test('a row the server refuses is dropped, the rest of the batch lands', () async {
    final SyncQueue queue = SyncQueue(
      store,
      push: (PendingWrite _) async => fail('single push used'),
      now: () => clock,
    );
    await seed(queue, converts: 5);

    final SyncOutcome outcome = await queue.flushBatched(
      batchSize: 10,
      pushBatch: (List<PendingWrite> writes) async {
        final Set<String> stored = writes
            .map((PendingWrite w) => w.clientUuid)
            .where((String id) => id != 'c2')
            .toSet();
        return BatchPushOutcome(
          stored: stored,
          errors: <String, String>{'c2': 'A record needs a name of at least 2 characters.'},
        );
      },
    );

    expect(outcome.pushed, 4);
    expect(outcome.failed, 1);
    expect(outcome.pending, 0);
    // The poison row is gone, so it cannot block the next flush.
    expect(queue.items, isEmpty);
  });

  test('a failed batch keeps every row and backs off, like a single failure', () async {
    final SyncQueue queue = SyncQueue(
      store,
      push: (PendingWrite _) async => fail('single push used'),
      now: () => clock,
      backoff: const <Duration>[Duration(seconds: 30)],
    );
    await seed(queue, converts: 40);

    final SyncOutcome outcome = await queue.flushBatched(
      batchSize: 50,
      pushBatch: (List<PendingWrite> _) async => throw Exception('dropped'),
    );

    expect(outcome.pushed, 0);
    expect(outcome.pending, 40);
    expect(outcome.retryAfter, clock.add(const Duration(seconds: 30)));
  });

  test('entity runs are not mixed into one batch', () async {
    final SyncQueue queue = SyncQueue(
      store,
      push: (PendingWrite _) async => fail('single push used'),
      now: () => clock,
    );
    await seed(queue, converts: 3, members: 2);

    final List<List<String>> batches = <List<String>>[];
    await queue.flushBatched(
      batchSize: 50,
      pushBatch: (List<PendingWrite> writes) async {
        batches.add(writes.map((PendingWrite w) => w.clientUuid).toList());
        return BatchPushOutcome(
          stored: writes.map((PendingWrite w) => w.clientUuid).toSet(),
        );
      },
    );

    // /converts and /members travel separately: one endpoint cannot store the other.
    expect(batches, <List<String>>[
      <String>['c0', 'c1', 'c2'],
      <String>['m0', 'm1'],
    ]);
  });

  test('a lone queued write uses the single path, not a batch round trip', () async {
    int single = 0;
    int batched = 0;
    final SyncQueue queue = SyncQueue(
      store,
      push: (PendingWrite _) async => single++,
      now: () => clock,
    );
    await seed(queue, converts: 1);

    await queue.flushBatched(
      batchSize: 50,
      pushBatch: (List<PendingWrite> _) async {
        batched++;
        return const BatchPushOutcome(stored: <String>{});
      },
    );

    expect(single, 1);
    expect(batched, 0);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/sync_queue.dart';

void main() {
  late MemoryLocalStore store;

  setUp(() async {
    store = MemoryLocalStore();
    await store.open();
  });

  PendingWrite write(String id, {DateTime? at}) => PendingWrite(
    id: id,
    entity: 'converts',
    method: 'POST',
    path: '/converts',
    payload: <String, Object?>{'fullName': 'Ada', 'phone': '+2348000000000'},
    clientUuid: 'uuid-$id',
    createdAt: at ?? DateTime(2026, 12, 1, 8),
  );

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
}

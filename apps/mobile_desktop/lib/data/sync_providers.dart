import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import 'local_store.dart';
import 'session.dart';
import 'sync_queue.dart';

/// Pushes one queued write to the API.
///
/// Uses the raw transport rather than a generated operation: the queue stores
/// the method + path, which keeps offline support working for endpoints added
/// later without regenerating a client-side switch. Body is the JSON the
/// generated DTO already produced, so the wire contract is unchanged.
Future<void> pushPendingWrite(Ref ref, PendingWrite write) async {
  final ApiClient api = ref.read(apiClientProvider);
  final String? token = ref.read(sessionProvider).accessToken;
  try {
    await api.transport.send(
      ApiRequest(
        method: write.method,
        url: write.path,
        baseUrl: api.baseUrl,
        headers: <String, String>{
          'accept': 'application/json',
          'content-type': 'application/json',
          if (token != null) 'authorization': 'Bearer $token',
          // The API treats this as an idempotency key.
          'x-client-uuid': write.clientUuid,
        },
        body: write.payload,
        expectStatus: null,
      ),
    );
  } on ApiException catch (e) {
    final bool permanent = e.statusCode >= 400 &&
        e.statusCode < 500 &&
        e.statusCode != 408 &&
        e.statusCode != 429;
    if (permanent) {
      throw PendingWriteRejected(e.statusCode, e.message);
    }
    rethrow;
  }
}

/// The one sync queue for the app.
final Provider<SyncQueue> syncQueueProvider = Provider<SyncQueue>((Ref ref) {
  final SyncQueue queue = SyncQueue(
    ref.read(localStoreProvider),
    push: (PendingWrite write) => pushPendingWrite(ref, write),
  );
  ref.onDispose(queue.dispose);
  // Restore the queue as soon as the app starts, so a crash mid-flush resumes.
  unawaited(queue.load());
  return queue;
});

/// Queue depth, kept in a small notifier so badges update immediately.
class PendingSyncCount extends Notifier<int> {
  StreamSubscription<int>? _subscription;

  @override
  int build() {
    final SyncQueue queue = ref.watch(syncQueueProvider);
    _subscription?.cancel();
    _subscription = queue.pendingChanges.listen((int count) => state = count);
    ref.onDispose(() => _subscription?.cancel());
    return queue.pending;
  }

  void refresh(int value) => state = value;
}

final NotifierProvider<PendingSyncCount, int> pendingSyncCountProvider =
    NotifierProvider<PendingSyncCount, int>(PendingSyncCount.new);

/// The result of the most recent flush, for the tooltip.
///
/// A Notifier rather than `StateProvider`: riverpod 3 moved the legacy
/// state-holder providers to a separate import, and this app avoids them
/// entirely so a future major version cannot break the shell.
class LastSync extends Notifier<AsyncValue<SyncOutcome>> {
  @override
  AsyncValue<SyncOutcome> build() =>
      const AsyncValue<SyncOutcome>.data(SyncOutcome(pushed: 0, failed: 0, pending: 0));

  void set(AsyncValue<SyncOutcome> value) => state = value;
}

final NotifierProvider<LastSync, AsyncValue<SyncOutcome>> lastSyncProvider =
    NotifierProvider<LastSync, AsyncValue<SyncOutcome>>(LastSync.new);

/// Drives one flush and publishes the outcome.
///
/// A plain Notifier rather than a provider that returns a closure: Riverpod
/// providers are rebuilt/disposed by design, and an imperative "flush now"
/// action should not carry the lifetime of a dependency.
class SyncRunner extends Notifier<SyncOutcome?> {
  @override
  SyncOutcome? build() => null;

  Future<SyncOutcome> flush() async {
    final SyncQueue queue = ref.read(syncQueueProvider);
    ref.read(lastSyncProvider.notifier).set(const AsyncValue<SyncOutcome>.loading());
    final SyncOutcome outcome = await queue.flush();
    ref
        .read(lastSyncProvider.notifier)
        .set(AsyncValue<SyncOutcome>.data(outcome));
    ref.read(pendingSyncCountProvider.notifier).refresh(outcome.pending);
    state = outcome;
    return outcome;
  }

  /// True when the API answers at all (a 401 still means reachable).
  Future<bool> probe() async {
    final ApiClient api = ref.read(apiClientProvider);
    try {
      await api.healthControllerHealth();
      return true;
    } on ApiException catch (e) {
      return e.statusCode != 0;
    } on SocketException {
      return false;
    }
  }

  /// Enqueues a domain write and, when online, immediately tries to flush it.
  ///
  /// Returns the queued write so the caller can render the optimistic row: that
  /// is what makes the form feel instant to a soul-winner standing in a street.
  Future<PendingWrite> enqueueWrite({
    required String entity,
    required String path,
    required Map<String, Object?> payload,
    required String clientUuid,
    String method = 'POST',
  }) async {
    final SyncQueue queue = ref.read(syncQueueProvider);
    final PendingWrite write = await queue.enqueue(
      entity: entity,
      method: method,
      path: path,
      payload: payload,
      clientUuid: clientUuid,
    );
    ref.read(pendingSyncCountProvider.notifier).refresh(queue.pending);

    final bool reachable = await probe();
    ref.read(offlineProvider.notifier).setOffline(!reachable);
    if (reachable) await flush();
    return write;
  }
}

final NotifierProvider<SyncRunner, SyncOutcome?> syncRunnerProvider =
    NotifierProvider<SyncRunner, SyncOutcome?>(SyncRunner.new);

/// Connectivity as the queue cares about it.
///
/// Kept deliberately small: the queue is the source of truth for durability,
/// and this provider only decides whether to *try* a flush. A failed attempt
/// never loses data — it just leaves the badge amber.
class OfflineState extends Notifier<bool> {
  @override
  bool build() => false;

  void setOffline(bool value) => state = value;
}

final NotifierProvider<OfflineState, bool> offlineProvider =
    NotifierProvider<OfflineState, bool>(OfflineState.new);

/// A UUID v4-shaped id for offline idempotency.
///
/// The API stores it as `converts.client_uuid`, so replaying the queue after a
/// crash can never create the same convert twice. Collisions would need two
/// devices to mint the same 122 random bits.
String newClientUuid() {
  final List<int> bytes = List<int>.generate(
    16,
    (_) => _random.nextInt(256),
    growable: false,
  );
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final String hex = bytes
      .map((int b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

final Random _random = Random.secure();

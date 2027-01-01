import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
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
    if (isPermanentRejection(e.statusCode)) {
      throw PendingWriteRejected(e.statusCode, e.message);
    }
    rethrow;
  }
}

/// Whether a status means "this record will never be accepted", as opposed to
/// "try again later".
///
/// Only the errors that say something is wrong with the *record* belong here:
/// 400 malformed, 403 forbidden, 404 gone, 409 conflict, 422 invalid. Everything
/// else must keep the write.
///
/// 401 is deliberately NOT permanent. It means the session expired — the
/// commonest failure in the field — and dropping the row there would throw away
/// work the user did on a phone with no signal, which is precisely the case the
/// queue exists for. 408, 425 and 429 are retries by definition, and any 5xx is
/// the server's problem. Phase 5.1 caught this: the test asserted a 401 keeps the
/// row and the code dropped it.
bool isPermanentRejection(int statusCode) {
  const Set<int> permanent = <int>{400, 403, 404, 409, 422};
  return permanent.contains(statusCode);
}

/// Bundles queued convert inserts into one `/converts/batch` request (4.2).
///
/// A phone back from a week offline has up to a hundred records; replaying them
/// one HTTP request at a time over a weak link is how a sync never completes. The
/// API answers per row, so a rejected record is reported by index and dropped
/// while the rest land — the queue keeps order because the batch is sent in
/// [PendingWrite.createdAt] order and applied in that order server-side.
///
/// Returns the clientUuids the server accepted, plus the ones it refused outright
/// (a validation failure the client must stop retrying).
Future<BatchPushResult> pushConvertBatch(
  Ref ref,
  List<PendingWrite> writes,
) async {
  final ApiClient api = ref.read(apiClientProvider);
  final String? token = ref.read(sessionProvider).accessToken;
  final Object? response = await api.transport.send(
    ApiRequest(
      method: 'POST',
      url: '/converts/batch',
      baseUrl: api.baseUrl,
      headers: <String, String>{
        'accept': 'application/json',
        'content-type': 'application/json',
        if (token != null) 'authorization': 'Bearer $token',
      },
      body: <String, Object?>{
        'records': writes.map((PendingWrite w) => w.payload).toList(),
      },
      expectStatus: null,
    ),
  );
  final Map<String, Object?> body =
      (response as Map?)?.cast<String, Object?>() ?? <String, Object?>{};
  final List<String> stored = <String>[];
  final List<String> rejected = <String>[];
  final List<String> errors = <String>[];
  final List<Object?> results =
      (body['results'] as List?) ?? const <Object?>[];
  for (final Object? raw in results) {
    final Map<String, Object?> row =
        (raw as Map?)?.cast<String, Object?>() ?? <String, Object?>{};
    final String? uuid = row['clientUuid'] as String?;
    if (row['ok'] == true) {
      if (uuid != null) stored.add(uuid);
    } else if (uuid != null) {
      rejected.add(uuid);
      errors.add('${row['error'] ?? 'rejected'}');
    }
  }
  return BatchPushResult(stored: stored, rejected: rejected, errors: errors);
}

/// What one `/converts/batch` call did, per row.
@immutable
class BatchPushResult {
  const BatchPushResult({
    required this.stored,
    required this.rejected,
    required this.errors,
  });

  final List<String> stored;

  /// Rows the server refused on their merits: retrying them forever would block
  /// every later write, so the queue drops exactly these.
  final List<String> rejected;

  final List<String> errors;
}

/// A write the server refused for good, kept until the person has seen it.
///
/// An offline edit or reassignment is accepted on the phone and only checked when
/// it syncs. If the server then says no (for example 403, the worker is outside
/// the leader's subtree), this record is what lets the screen say so.
@immutable
class RejectedWrite {
  const RejectedWrite({
    required this.entity,
    required this.path,
    required this.clientUuid,
    required this.statusCode,
    required this.message,
    required this.at,
  });

  final String entity;
  final String path;
  final String clientUuid;
  final int statusCode;

  /// The server's message. Kept for the developer; the screen words its own.
  final String message;
  final DateTime at;

  Map<String, Object?> toJson() => <String, Object?>{
    'entity': entity,
    'path': path,
    'clientUuid': clientUuid,
    'statusCode': statusCode,
    'message': message,
    'at': at.toIso8601String(),
  };

  factory RejectedWrite.fromJson(Map<String, Object?> json) => RejectedWrite(
    entity: json['entity']! as String,
    path: json['path']! as String,
    clientUuid: json['clientUuid']! as String,
    statusCode: (json['statusCode'] as num?)?.toInt() ?? 0,
    message: json['message'] as String? ?? '',
    at: DateTime.tryParse(json['at'] as String? ?? '') ?? DateTime.now(),
  );
}

/// Refused writes, newest last. Persisted, so a refusal that arrives while the
/// person has closed the app is still there when they open it again.
class RejectedWrites extends Notifier<List<RejectedWrite>> {
  static const String _key = 'sync_rejections';

  @override
  List<RejectedWrite> build() {
    unawaited(_load());
    return const <RejectedWrite>[];
  }

  Future<void> _load() async {
    final LocalStore store = ref.read(localStoreProvider);
    await store.open();
    final Object? raw = await store.read(_key);
    if (raw is! List) return;
    final List<RejectedWrite> saved = raw
        .map((Object? e) =>
            RejectedWrite.fromJson(Map<String, Object?>.from(e! as Map)))
        .toList();
    // Anything recorded before the load finished is newer: keep it last.
    final Set<String> seen = state.map((RejectedWrite r) => r.clientUuid).toSet();
    state = <RejectedWrite>[
      ...saved.where((RejectedWrite r) => !seen.contains(r.clientUuid)),
      ...state,
    ];
  }

  void record(RejectedWrite write) {
    state = <RejectedWrite>[
      ...state.where((RejectedWrite r) => r.clientUuid != write.clientUuid),
      write,
    ];
    unawaited(_persist());
  }

  /// The person has read it and closed it.
  void dismiss(String clientUuid) {
    state = state.where((RejectedWrite r) => r.clientUuid != clientUuid).toList();
    unawaited(_persist());
  }

  Future<void> _persist() async {
    final LocalStore store = ref.read(localStoreProvider);
    await store.open();
    await store.write(
      _key,
      state.map((RejectedWrite r) => r.toJson()).toList(),
    );
  }
}

final NotifierProvider<RejectedWrites, List<RejectedWrite>> rejectedWritesProvider =
    NotifierProvider<RejectedWrites, List<RejectedWrite>>(RejectedWrites.new);

/// What happened to a write the person just made.
enum WriteOutcome {
  /// The server accepted it.
  sent,

  /// Kept on this phone; it is checked when it syncs.
  queued,

  /// The server refused it. See [WriteReport.rejection].
  rejected,
}

@immutable
class WriteReport {
  const WriteReport(this.outcome, {this.rejection});

  final WriteOutcome outcome;
  final RejectedWrite? rejection;
}

/// The one sync queue for the app.
final Provider<SyncQueue> syncQueueProvider = Provider<SyncQueue>((Ref ref) {
  final SyncQueue queue = SyncQueue(
    ref.read(localStoreProvider),
    push: (PendingWrite write) => pushPendingWrite(ref, write),
    onRejected: (PendingWrite write, int statusCode, String message) {
      ref
          .read(rejectedWritesProvider.notifier)
          .record(
            RejectedWrite(
              entity: write.entity,
              path: write.path,
              clientUuid: write.clientUuid,
              statusCode: statusCode,
              message: message,
              at: DateTime.now(),
            ),
          );
    },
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
  Timer? _retryTimer;
  bool _disposed = false;

  @override
  SyncOutcome? build() {
    ref.onDispose(() {
      _disposed = true;
      _retryTimer?.cancel();
    });
    return null;
  }

  /// Runs one flush and, if the queue is waiting on a backoff, arms exactly one
  /// timer for when it is due.
  ///
  /// One timer, not a periodic poll: a device that has been offline for hours
  /// should wake up when the next retry is due, not every few seconds. The timer
  /// is replaced rather than stacked, so repeated connectivity events cannot
  /// multiply attempts (the bug the queue's `_running` guard only half fixed).
  Future<SyncOutcome> flush() async {
    final SyncQueue queue = ref.read(syncQueueProvider);
    ref.read(lastSyncProvider.notifier).set(const AsyncValue<SyncOutcome>.loading());
    // Batching is worth it only when there is a backlog; a single queued write
    // (the common case, made while online) must not pay for a batch round trip.
    final SyncOutcome outcome = queue.pending > 1
        ? await queue.flushBatched(
            pushBatch: (List<PendingWrite> writes) async {
              final BatchPushResult result = await pushConvertBatch(ref, writes);
              return BatchPushOutcome(
                stored: result.stored.toSet(),
                errors: <String, String>{
                  for (int i = 0; i < result.rejected.length; i++)
                    result.rejected[i]: i < result.errors.length
                        ? result.errors[i]
                        : 'rejected',
                },
              );
            },
          )
        : await queue.flush();
    ref
        .read(lastSyncProvider.notifier)
        .set(AsyncValue<SyncOutcome>.data(outcome));
    ref.read(pendingSyncCountProvider.notifier).refresh(outcome.pending);
    if (outcome.pending == 0) {
      ref.read(offlineProvider.notifier).setOffline(false);
    }
    _armRetry(outcome);
    state = outcome;
    return outcome;
  }

  void _armRetry(SyncOutcome outcome) {
    _retryTimer?.cancel();
    final DateTime? due = outcome.retryAfter;
    if (due == null || outcome.pending == 0) return;
    final Duration wait = due.difference(DateTime.now());
    _retryTimer = Timer(
      wait.isNegative ? Duration.zero : wait,
      () {
        if (_disposed) return;
        unawaited(flush());
      },
    );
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

  /// Sends an edit or reassignment and reports what became of it.
  ///
  /// The same queue as every other write, so an offline edit is kept and replayed
  /// in order, and a conflict follows the existing rule (the arriving write wins
  /// and the server records the losing values). The difference from
  /// [enqueueWrite] is the answer: the caller learns whether the server accepted
  /// the write now, or will check it later, or refused it.
  Future<WriteReport> submitWrite({
    required String entity,
    required String path,
    required Map<String, Object?> payload,
    required String clientUuid,
    String method = 'PATCH',
  }) async {
    final SyncQueue queue = ref.read(syncQueueProvider);
    await queue.enqueue(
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

    for (final RejectedWrite r in ref.read(rejectedWritesProvider)) {
      if (r.clientUuid == clientUuid) {
        return WriteReport(WriteOutcome.rejected, rejection: r);
      }
    }
    final bool stillQueued = queue.items.any(
      (PendingWrite w) => w.clientUuid == clientUuid,
    );
    return WriteReport(stillQueued ? WriteOutcome.queued : WriteOutcome.sent);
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

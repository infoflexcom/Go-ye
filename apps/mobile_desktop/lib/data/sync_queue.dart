import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../common/language.dart';
import 'local_store.dart';

/// A write that happened offline and has not reached the server yet.
///
/// The record itself travels in [payload]; [clientUuid] is the idempotency key
/// the API stores in `converts.client_uuid`, so replaying the queue after a
/// crash can never create the same convert twice.
@immutable
class PendingWrite {
  const PendingWrite({
    required this.id,
    required this.entity,
    required this.method,
    required this.path,
    required this.payload,
    required this.clientUuid,
    required this.createdAt,
    this.attempts = 0,
    this.lastError,
    this.nextAttemptAt,
  });

  /// Queue-local id (never sent to the server).
  final String id;

  /// `converts`, `members`, `followup_tasks`, … — used for grouping and stats.
  final String entity;
  final String method;
  final String path;
  final Map<String, Object?> payload;
  final String clientUuid;
  final DateTime createdAt;
  final int attempts;
  final String? lastError;

  /// When to try this item again after a transport failure. Backoff is stored,
  /// not recomputed from `attempts` at read time, so a restart resumes the same
  /// schedule instead of hammering a server that was down a minute ago.
  final DateTime? nextAttemptAt;

  Map<String, Object?> toJson() => <String, Object?>{
    'id': id,
    'entity': entity,
    'method': method,
    'path': path,
    'payload': payload,
    'clientUuid': clientUuid,
    'createdAt': createdAt.toIso8601String(),
    'attempts': attempts,
    'lastError': lastError,
    'nextAttemptAt': nextAttemptAt?.toIso8601String(),
  };

  factory PendingWrite.fromJson(Map<String, Object?> json) => PendingWrite(
    id: json['id']! as String,
    entity: json['entity']! as String,
    method: json['method']! as String,
    path: json['path']! as String,
    payload: Map<String, Object?>.from(json['payload']! as Map),
    clientUuid: json['clientUuid']! as String,
    createdAt: DateTime.parse(json['createdAt']! as String),
    attempts: (json['attempts'] as num?)?.toInt() ?? 0,
    lastError: json['lastError'] as String?,
    nextAttemptAt: json['nextAttemptAt'] == null
        ? null
        : DateTime.tryParse(json['nextAttemptAt']! as String),
  );

  PendingWrite copyWith({
    int? attempts,
    String? lastError,
    DateTime? nextAttemptAt,
  }) => PendingWrite(
    id: id,
    entity: entity,
    method: method,
    path: path,
    payload: payload,
    clientUuid: clientUuid,
    createdAt: createdAt,
    attempts: attempts ?? this.attempts,
    lastError: lastError ?? this.lastError,
    nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
  );

  /// True while the backoff for this item has not elapsed.
  bool isWaiting(DateTime now) =>
      nextAttemptAt != null && nextAttemptAt!.isAfter(now);
}

/// The result of one push attempt, so the UI can say what is really happening.
@immutable
class SyncOutcome {
  const SyncOutcome({
    required this.pushed,
    required this.failed,
    required this.pending,
    this.reason,
    this.retryAfter,
    this.waiting = 0,
  });

  final int pushed;
  final int failed;

  /// Items still queued after this attempt.
  final int pending;

  /// Why the attempt stopped early (offline, auth, validation).
  final String? reason;

  /// When the queue will try the head item again (null = nothing waiting).
  final DateTime? retryAfter;

  /// Items still inside their backoff window, i.e. not attempted this run.
  final int waiting;

  bool get isSuccess => failed == 0;

  /// True when some writes landed and some did not: the state a "partial sync"
  /// banner has to describe, and the one that used to be indistinguishable from
  /// a clean run because only the pushed count survived.
  bool get isPartial => pushed > 0 && (pending > 0 || failed > 0);
}

/// Serialises [PendingWrite]s onto disk and replays them in order.
///
/// Replay order is FIFO by [PendingWrite.createdAt]: a convert must exist before
/// a follow-up task can reference it. A rejected write (4xx other than 408/429)
/// is dropped with its error recorded, because retrying a validation failure
/// forever would block every write behind it. Transport failures keep the item
/// and stop the run, so the next connectivity event resumes exactly where it
/// stopped.
class SyncQueue {
  SyncQueue(
    this._store, {
    required Future<void> Function(PendingWrite write) push,
    String queueKey = 'sync_queue',
    this.now = DateTime.now,
    List<Duration>? backoff,
    this.onRejected,
  }) : _push = push,
       _queueKey = queueKey,
       _backoff = backoff ??
           const <Duration>[
             Duration(seconds: 30),
             Duration(minutes: 2),
             Duration(minutes: 10),
             Duration(minutes: 30),
           ];

  final LocalStore _store;
  final Future<void> Function(PendingWrite write) _push;

  /// Told about every write the server refused for good (dropped from the queue).
  ///
  /// The write is gone by the time this runs, so without it a refused offline
  /// edit or reassignment would vanish without a word to the person who made it.
  final void Function(PendingWrite write, int statusCode, String message)?
  onRejected;
  final String _queueKey;

  /// Injected so tests can advance the clock instead of sleeping.
  final DateTime Function() now;

  /// Retry ladder after a transport failure. The last value repeats: a device
  /// that has been offline for a day should not be retrying every 30 seconds.
  final List<Duration> _backoff;

  /// The wait *before* the next attempt, given how many have already failed.
  ///
  /// One failure means the first rung (30s), not the second: indexing by
  /// `attempts` directly made the first retry wait two minutes and reached the
  /// longest delay one failure early. `clamp` returns num, hence the cast.
  Duration backoffFor(int attempts) =>
      _backoff[(attempts - 1).clamp(0, _backoff.length - 1).toInt()];

  final List<PendingWrite> _items = <PendingWrite>[];
  final StreamController<int> _pendingController =
      StreamController<int>.broadcast();
  bool _loaded = false;
  bool _running = false;
  int _seq = 0;

  /// Current queue depth, for the "N waiting to sync" badge.
  Stream<int> get pendingChanges => _pendingController.stream;

  int get pending => _items.length;

  List<PendingWrite> get items => List<PendingWrite>.unmodifiable(_items);

  Future<void> load() async {
    if (_loaded) return;
    final Object? raw = await _store.read(_queueKey);
    if (raw is List) {
      _items
        ..clear()
        ..addAll(
          raw.map((Object? e) => PendingWrite.fromJson(
            Map<String, Object?>.from(e as Map),
          )),
        );
    }
    _loaded = true;
    _emit();
  }

  void _emit() {
    if (!_pendingController.isClosed) _pendingController.add(_items.length);
  }

  Future<void> _persist() async {
    await _store.write(
      _queueKey,
      _items.map((PendingWrite w) => w.toJson()).toList(),
    );
    _emit();
  }

  /// Adds a write and persists the queue. Returns the queued item.
  Future<PendingWrite> enqueue({
    required String entity,
    required String method,
    required String path,
    required Map<String, Object?> payload,
    required String clientUuid,
    DateTime? createdAt,
  }) async {
    await load();
    final PendingWrite write = PendingWrite(
      id: 'q${DateTime.now().microsecondsSinceEpoch}_${_seq++}',
      entity: entity,
      method: method,
      path: path,
      payload: payload,
      clientUuid: clientUuid,
      createdAt: createdAt ?? DateTime.now(),
    );
    _items.add(write);
    await _persist();
    return write;
  }

  /// Drains the queue. Safe to call repeatedly; a second concurrent call is a
  /// no-op, which matters because reconnect events can fire in bursts.
  ///
  /// Items inside their backoff window are skipped, not failed: a device that
  /// has just lost signal must not mark every pending row as an error. When every
  /// remaining item is waiting, the run reports `waiting` and stops, so the UI can
  /// say "retrying in 2 minutes" instead of spinning.
  Future<SyncOutcome> flush() async {
    await load();
    if (_running) {
      return SyncOutcome(
        pushed: 0,
        failed: 0,
        pending: _items.length,
        reason: 'already running',
      );
    }
    _running = true;
    int pushed = 0;
    int failed = 0;
    String? reason;
    DateTime? retryAfter;
    int waiting = 0;
    try {
      // Sort is defensive: a restored queue could arrive out of order.
      _items.sort(
        (PendingWrite a, PendingWrite b) => a.createdAt.compareTo(b.createdAt),
      );
      // Walk a copy: items may be removed while iterating.
      //
      // A waiting item STOPS the run; it does not get skipped. Skipping it let a
      // newer write overtake an older one that is merely in a backoff window, which
      // reorders the user's records on the server — a convert created first could
      // land second, and a follower created after their leader could arrive first.
      // The queue is ordered precisely so that cannot happen, and the order the user
      // worked in is the only order that makes sense to replay.
      for (final PendingWrite head in List<PendingWrite>.of(_items)) {
        final DateTime clock = now();
        if (head.isWaiting(clock)) {
          waiting++;
          retryAfter ??= head.nextAttemptAt;
          reason ??= 'waiting to retry';
          break;
        }
        try {
          await _push(head);
          _items.remove(head);
          pushed++;
        } on PendingWriteRejected catch (e) {
          _items.remove(head);
          failed++;
          onRejected?.call(head, e.statusCode, e.message);
          debugPrint(
            'sync: dropping rejected ${head.entity}/${head.clientUuid}: '
            '${e.message}',
          );
        } catch (e) {
          // Transport or auth problem: keep the item, schedule the retry and
          // stop. Resuming later preserves the order the user created records
          // in, and the backoff stops a dead server being hammered.
          final int attempts = head.attempts + 1;
          final DateTime next = clock.add(backoffFor(attempts));
          final int index = _items.indexOf(head);
          if (index >= 0) {
            _items[index] = head.copyWith(
              attempts: attempts,
              lastError: e.toString(),
              nextAttemptAt: next,
            );
          }
          waiting++;
          retryAfter = next;
          reason = e.toString();
          break;
        }
        await _persist();
      }
    } finally {
      _running = false;
      await _persist();
    }
    return SyncOutcome(
      pushed: pushed,
      failed: failed,
      pending: _items.length,
      reason: reason,
      retryAfter: retryAfter,
      waiting: waiting,
    );
  }

  /// Drains the queue in batches of [batchSize], using [pushBatch] for groups of
  /// more than one item (Phase 4.2).
  ///
  /// Only homogeneous runs are batched — the same entity, method and path, and
  /// only inserts (a PATCH carries a per-row version and must not be merged with
  /// anything). Anything else falls through to the single-item [flush] path, so
  /// this optimises the bulk case without inventing a second set of semantics.
  Future<SyncOutcome> flushBatched({
    required Future<BatchPushOutcome> Function(List<PendingWrite> writes) pushBatch,
    int batchSize = 50,
  }) async {
    await load();
    if (_running) {
      return SyncOutcome(
        pushed: 0,
        failed: 0,
        pending: _items.length,
        reason: 'already running',
      );
    }
    _running = true;
    int pushed = 0;
    int failed = 0;
    String? reason;
    DateTime? retryAfter;
    int waiting = 0;
    try {
      _items.sort(
        (PendingWrite a, PendingWrite b) => a.createdAt.compareTo(b.createdAt),
      );
      while (_items.isNotEmpty) {
        final DateTime clock = now();
        final PendingWrite head = _items.first;
        if (head.isWaiting(clock)) {
          waiting = _items.length;
          retryAfter = head.nextAttemptAt;
          break;
        }
        final List<PendingWrite> group = _items
            .takeWhile(
              (PendingWrite w) =>
                  w.entity == head.entity &&
                  w.method == head.method &&
                  w.path == head.path &&
                  !w.isWaiting(clock),
            )
            .take(batchSize)
            .toList();

        if (group.length == 1 || head.method != 'POST') {
          try {
            await _push(head);
            _items.remove(head);
            pushed++;
          } on PendingWriteRejected catch (e) {
            _items.remove(head);
            failed++;
            onRejected?.call(head, e.statusCode, e.message);
            debugPrint('sync: dropping rejected ${head.entity}/${head.clientUuid}: ${e.message}');
          } catch (e) {
            final int attempts = head.attempts + 1;
            final DateTime next = clock.add(backoffFor(attempts));
            _items[0] = head.copyWith(
              attempts: attempts,
              lastError: e.toString(),
              nextAttemptAt: next,
            );
            waiting = _items.length;
            retryAfter = next;
            reason = e.toString();
            break;
          }
          await _persist();
          continue;
        }

        try {
          final BatchPushOutcome result = await pushBatch(group);
          for (final PendingWrite w in group) {
            _items.remove(w);
            if (result.stored.contains(w.clientUuid)) {
              pushed++;
            } else {
              failed++;
              onRejected?.call(w, 422, result.errorFor(w.clientUuid));
              debugPrint('sync: dropping ${w.entity}/${w.clientUuid}: ${result.errorFor(w.clientUuid)}');
            }
          }
          await _persist();
        } catch (e) {
          // The batch failed as a whole (transport): keep every row, schedule
          // one retry for the head and stop, exactly like the single path.
          final int attempts = head.attempts + 1;
          final DateTime next = clock.add(backoffFor(attempts));
          final int index = _items.indexOf(head);
          if (index >= 0) {
            _items[index] = head.copyWith(
              attempts: attempts,
              lastError: e.toString(),
              nextAttemptAt: next,
            );
          }
          waiting = _items.length;
          retryAfter = next;
          reason = e.toString();
          break;
        }
      }
    } finally {
      _running = false;
      await _persist();
    }
    return SyncOutcome(
      pushed: pushed,
      failed: failed,
      pending: _items.length,
      reason: reason,
      retryAfter: retryAfter,
      waiting: waiting,
    );
  }

  /// Drops everything (sign-out, or a "remove my data" request).
  Future<void> clear() async {
    _items.clear();
    await _persist();
  }

  Future<void> dispose() async {
    await _pendingController.close();
  }
}

/// The outcome of one batch push, keyed by clientUuid.
@immutable
class BatchPushOutcome {
  const BatchPushOutcome({required this.stored, this.errors = const <String, String>{}});

  final Set<String> stored;
  final Map<String, String> errors;

  String errorFor(String clientUuid) => errors[clientUuid] ?? 'rejected';
}

/// Thrown by the push callback when the server permanently refuses a write.
class PendingWriteRejected implements Exception {
  PendingWriteRejected(this.statusCode, this.message);
  final int statusCode;
  final String message;

  @override
  String toString() => 'PendingWriteRejected($statusCode): $message';
}

/// Human-readable label for the sync chip.
///
/// Order matters: an unsaveable change is the only thing the user must act on,
/// then "some landed, some did not" (the partial state that used to read as
/// success), then a plain wait, and only then "all synced".
String describeOutcome(SyncOutcome outcome, {Strings? strings}) {
  // The language is passed in rather than read from a global: this function also
  // runs in tests and in the sync runner, where there is no widget tree.
  final Strings t = strings ?? const Strings(GoYeLanguage.en);
  if (outcome.failed > 0) {
    return t.get('syncFailed', <String, Object?>{'count': outcome.failed});
  }
  if (outcome.isPartial) {
    return t.get('syncPartial', <String, Object?>{
      'saved': outcome.pushed,
      'waiting': outcome.pending,
    });
  }
  if (outcome.pending > 0) {
    final DateTime? retry = outcome.retryAfter;
    if (retry != null) {
      final int seconds = retry.difference(DateTime.now()).inSeconds;
      if (seconds > 0) {
        // Not `in`: that is a Dart keyword.
        final String wait = seconds >= 60
            ? t.get('minutesShort', <String, Object?>{
                'count': (seconds / 60).ceil(),
              })
            : t.get('secondsShort', <String, Object?>{'count': seconds});
        return t.get('syncWaitingRetry', <String, Object?>{
          'count': outcome.pending,
          'in': wait,
        });
      }
    }
    return t.get('syncWaiting', <String, Object?>{'count': outcome.pending});
  }
  return t.get('syncAllDone');
}

/// Convenience for the offline badge in tests and the UI.
String queueBadgeLabel(int pending, {Strings? strings}) {
  final Strings t = strings ?? const Strings(GoYeLanguage.en);
  return pending == 0
      ? t.get('synced')
      : t.get('pendingSync', <String, Object?>{'count': pending});
}

/// Encodes a queue payload for logs without exposing personal data.
String redactedPayload(Map<String, Object?> payload) {
  final Iterable<String> keys = payload.keys.where(
    (String k) => k != 'fullName' && k != 'full_name' && k != 'phone',
  );
  return jsonEncode(<String, Object?>{for (final String k in keys) k: payload[k]});
}

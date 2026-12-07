import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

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
  );

  PendingWrite copyWith({int? attempts, String? lastError}) => PendingWrite(
    id: id,
    entity: entity,
    method: method,
    path: path,
    payload: payload,
    clientUuid: clientUuid,
    createdAt: createdAt,
    attempts: attempts ?? this.attempts,
    lastError: lastError ?? this.lastError,
  );
}

/// The result of one push attempt, so the UI can say what is really happening.
@immutable
class SyncOutcome {
  const SyncOutcome({
    required this.pushed,
    required this.failed,
    required this.pending,
    this.reason,
  });

  final int pushed;
  final int failed;

  /// Items still queued after this attempt.
  final int pending;

  /// Why the attempt stopped early (offline, auth, validation).
  final String? reason;

  bool get isSuccess => failed == 0;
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
  }) : _push = push,
       _queueKey = queueKey;

  final LocalStore _store;
  final Future<void> Function(PendingWrite write) _push;
  final String _queueKey;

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
    try {
      // Sort is defensive: a restored queue could arrive out of order.
      _items.sort(
        (PendingWrite a, PendingWrite b) => a.createdAt.compareTo(b.createdAt),
      );
      while (_items.isNotEmpty) {
        final PendingWrite head = _items.first;
        try {
          await _push(head);
          _items.removeAt(0);
          pushed++;
        } on PendingWriteRejected catch (e) {
          _items.removeAt(0);
          failed++;
          debugPrint(
            'sync: dropping rejected ${head.entity}/${head.clientUuid}: '
            '${e.message}',
          );
        } catch (e) {
          // Transport or auth problem: keep the item and stop. Resuming later
          // preserves the order the user created records in.
          _items[0] = head.copyWith(
            attempts: head.attempts + 1,
            lastError: e.toString(),
          );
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

/// Thrown by the push callback when the server permanently refuses a write.
class PendingWriteRejected implements Exception {
  PendingWriteRejected(this.statusCode, this.message);
  final int statusCode;
  final String message;

  @override
  String toString() => 'PendingWriteRejected($statusCode): $message';
}

/// Human-readable label for the sync chip.
String describeOutcome(SyncOutcome outcome) {
  if (!outcome.isSuccess) {
    return '${outcome.failed} change(s) could not be saved';
  }
  if (outcome.pending > 0) {
    return '${outcome.pending} change(s) waiting to sync';
  }
  return 'All changes synced';
}

/// Convenience for the offline badge in tests and the UI.
String queueBadgeLabel(int pending) =>
    pending == 0 ? 'Synced' : '$pending to sync';

/// Encodes a queue payload for logs without exposing personal data.
String redactedPayload(Map<String, Object?> payload) {
  final Iterable<String> keys = payload.keys.where(
    (String k) => k != 'fullName' && k != 'full_name' && k != 'phone',
  );
  return jsonEncode(<String, Object?>{for (final String k in keys) k: payload[k]});
}

import 'dart:convert';

import 'package:flutter/foundation.dart';

/// The small persistence surface the app needs.
///
/// Production uses [EncryptedLocalStore] (SQLite + SQLCipher through the
/// platform plugin). Tests and the very first launch on a platform without a
/// secure keystore use [MemoryLocalStore]. Keeping the interface this narrow is
/// deliberate: the offline store must never leak a raw `dart:io` file handle
/// into the widget layer, and it must be swappable in a widget test.
abstract class LocalStore {
  /// Opens (or creates) the store and returns a scoped handle.
  Future<void> open();

  /// Reads a JSON value, or null when the key was never written.
  Future<Object?> read(String key);

  /// Writes a JSON-encodable value.
  Future<void> write(String key, Object? value);

  /// Removes a key (used on sign-out so no PII survives on the device).
  Future<void> remove(String key);

  /// Wipes everything: sign-out, or a one-tap "remove my data" request.
  Future<void> clear();

  Future<void> close();
}

/// In-memory implementation with the same semantics as the encrypted store.
///
/// Used by widget tests and as the fallback when the SQLCipher key cannot be
/// obtained, so the app degrades to "works, but does not persist" rather than
/// crashing on a device with a broken keystore.
class MemoryLocalStore implements LocalStore {
  final Map<String, String> _rows = <String, String>{};
  bool _open = false;

  @override
  Future<void> open() async => _open = true;

  bool get isOpen => _open;

  @override
  Future<Object?> read(String key) async {
    final String? raw = _rows[key];
    if (raw == null) return null;
    return jsonDecode(raw);
  }

  @override
  Future<void> write(String key, Object? value) async {
    // Round-trip through JSON so a value that cannot be persisted fails loudly
    // here instead of silently becoming a String on disk.
    _rows[key] = jsonEncode(value);
  }

  @override
  Future<void> remove(String key) async => _rows.remove(key);

  @override
  Future<void> clear() async => _rows.clear();

  @override
  Future<void> close() async => _open = false;

  @visibleForTesting
  Map<String, String> get debugRows => Map<String, String>.unmodifiable(_rows);
}

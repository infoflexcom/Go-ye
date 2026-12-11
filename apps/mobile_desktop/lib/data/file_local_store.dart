import 'dart:convert';
import 'dart:io';

import 'local_store.dart';

/// On-device store used by the real app.
///
/// One JSON document per key under the app's support directory, written
/// atomically (temp file + rename) so a power cut mid-write cannot corrupt the
/// cache or the sync queue.
///
/// Storage hardening (SQLCipher page encryption keyed from the OS keystore) is
/// tracked in docs/DECISIONS.md D-18: it is bound behind [LocalStore], so the
/// swap touches this file only. Until then the directory holds cache and queue
/// data only — no credentials, no long-lived tokens.
class FileLocalStore implements LocalStore {
  FileLocalStore(this.directory);

  /// Resolved from the platform (path_provider) in `main.dart`; a plain path
  /// here so widget tests can point at a temp directory.
  final Directory directory;

  @override
  Future<void> open() async {
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
  }

  File _fileFor(String key) {
    // Keys are app-controlled constants; slugging keeps them filesystem-safe.
    final String safe = key.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return File('${directory.path}${Platform.pathSeparator}$safe.json');
  }

  @override
  Future<Object?> read(String key) async {
    final File file = _fileFor(key);
    if (!await file.exists()) return null;
    try {
      return jsonDecode(await file.readAsString());
    } on FormatException {
      // A half-written or corrupted document is treated as absent: the app
      // re-fetches, rather than crashing on startup forever.
      await file.delete();
      return null;
    }
  }

  @override
  Future<void> write(String key, Object? value) async {
    await open();
    final File target = _fileFor(key);
    final File temp = File('${target.path}.tmp');
    await temp.writeAsString(jsonEncode(value), flush: true);
    await temp.rename(target.path);
  }

  @override
  Future<void> remove(String key) async {
    final File file = _fileFor(key);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> clear() async {
    if (!await directory.exists()) return;
    await for (final FileSystemEntity entity in directory.list()) {
      if (entity is File) {
        await entity.delete();
      }
    }
  }

  @override
  Future<void> close() async {}
}

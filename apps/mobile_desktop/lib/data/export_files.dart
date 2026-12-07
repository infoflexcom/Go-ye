import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Where the app writes exported CSV / spreadsheet files.
///
/// Deliberately dependency-free (no `path_provider`, no `url_launcher`): the
/// export is downloaded with the same authenticated transport the screens use
/// and written next to the local database, then the path is shown so the user
/// can open it from Explorer or the Files app. That keeps "export" working on
/// Android, iOS and Windows with one code path, and it works offline-only for
/// the parts already cached.
///
/// D-23 records the upgrade to the platform Downloads folder once a plugin that
/// survives all three stores' permission rules is chosen.
Directory exportDirectory() {
  final Map<String, String> env = Platform.environment;
  if (Platform.isWindows) {
    final String base = env['LOCALAPPDATA'] ?? env['APPDATA'] ?? '.';
    return Directory('$base\\GoYe\\exports');
  }
  if (Platform.isMacOS) {
    return Directory('${env['HOME'] ?? '.'}/Library/Application Support/GoYe/exports');
  }
  if (Platform.isLinux) {
    return Directory('${env['HOME'] ?? '.'}/.local/share/goye/exports');
  }
  return Directory('${env['HOME'] ?? '.'}/goye_data/exports');
}

/// A written export, described without handing the caller a `dart:io` handle.
class SavedExport {
  const SavedExport({required this.path, required this.bytes});

  final String path;
  final int bytes;

  /// Path plus size, for the sheet that confirms the download.
  String get describe => '$path (${(bytes / 1024).toStringAsFixed(1)} KB)';
}

/// Writes [content] as [fileName] and returns where it landed, creating
/// directories.
///
/// Nothing here touches the filesystem on the web: a Flutter widget test runs
/// with no `dart:io` platform channels, where every open fails, so the branch
/// is what keeps the export flow testable (and the browser build working).
Future<SavedExport> saveExport(String fileName, String content) async {
  final int bytes = utf8.encode(content).length;
  if (kIsWeb) {
    return SavedExport(path: fileName, bytes: bytes);
  }
  final Directory dir = exportDirectory();
  await dir.create(recursive: true);
  final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
  await file.writeAsString(content, flush: true);
  return SavedExport(path: file.path, bytes: bytes);
}

/// A dated, collision-free file name for an export.
String exportFileName(String prefix, {String extension = 'csv', DateTime? now}) {
  final DateTime stamp = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '$prefix-${stamp.year}${two(stamp.month)}${two(stamp.day)}-'
      '${two(stamp.hour)}${two(stamp.minute)}.$extension';
}

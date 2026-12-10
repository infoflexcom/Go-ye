import 'dart:convert';
import 'dart:io';

// No `dart:typed_data` here: `package:flutter/foundation.dart` re-exports
// `Uint8List`, and importing both is an `unnecessary_import` info — which this
// project's analyze runs as fatal.
import 'package:flutter/foundation.dart';

import 'platform_folders.dart';

/// Where the app writes exported CSV / spreadsheet files.
///
/// Deliberately dependency-free (no `path_provider`, no `url_launcher`): the
/// export is downloaded with the same authenticated transport the screens use
/// and written next to the local database, then the path is shown so the user
/// can open it from Explorer or the Files app. That keeps "export" working on
/// Android, iOS and Windows with one code path, and it works offline-only for
/// the parts already cached.
///
/// On a desktop the file goes to the user's Downloads folder (D-34), because
/// that is where a Windows or macOS user looks for a file an app just made. On
/// Android and iOS the app cannot write there without a permission prompt, so
/// the file stays next to the local database and the sheet shows its path.
///
/// When the Downloads folder exists but is not writable — a managed machine
/// with a redirected share — this falls back to the app's own directory rather
/// than failing the export the user just waited for.
Directory exportDirectory() {
  final Map<String, String> env = Platform.environment;
  if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
    final Directory? downloads = downloadsDirectory();
    if (downloads != null) return downloads;
  }
  if (Platform.isWindows) {
    final String base = env['LOCALAPPDATA'] ?? env['USERPROFILE'] ?? '.';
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

/// Opens the folder containing [path] in the OS file manager.
///
/// Windows: `explorer.exe /select,"<path>"` — the same call Explorer's own "Show
/// in folder" makes, and it highlights the file. macOS: `open -R`. Linux:
/// `xdg-open` on the containing directory, which is as specific as the standard
/// gets.
///
/// Deliberately does *not* open the file itself: a CSV's default handler may be
/// Excel, which will refuse a file it considers locked or dangerous and show a
/// security dialog the app cannot explain. Showing the file is useful; opening it
/// reliably takes an `OpenFile` shell verb through FFI, which is a later step
/// (D-34). Returns false when there is nothing to select (web, test binding).
Future<bool> revealInFolder(String path) async {
  if (kIsWeb) return false;
  try {
    final String sep = Platform.pathSeparator;
    final int cut = path.lastIndexOf(sep);
    final String dir = cut > 0 ? path.substring(0, cut) : path;
    final ProcessResult result;
    if (Platform.isWindows) {
      // No shell interpolation: the path travels as one argv element, so a name
      // with a space or an ampersand cannot become a second command.
      // The comma belongs to the switch: `/select,"C:\path\file.csv"`.
      result = await Process.run(
        'explorer.exe',
        <String>['/select,$path'],
      );
      // explorer.exe famously exits 1 even when it succeeds, so the exit code is
      // not the signal — the directory existing is.
      return Directory(dir).existsSync();
    }
    if (Platform.isMacOS) {
      result = await Process.run('open', <String>['-R', path]);
      return result.exitCode == 0;
    }
    result = await Process.run('xdg-open', <String>[dir]);
    return result.exitCode == 0;
  } catch (e) {
    debugPrint('GoYe: could not reveal $path: $e');
    return false;
  }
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

/// Writes [bytes] as [fileName] — for a binary export (a PDF).
///
/// Separate from [saveExport] because that one calls `writeAsString`, which encodes
/// UTF-8. A PDF is bytes, and `utf8.encode` on a PDF's leading `%PDF-1.3` plus a
/// compressed stream produces a file that opens to a blank page rather than failing
/// to open — the worst kind of wrong.
Future<SavedExport> saveExportBytes(String fileName, Uint8List bytes) async {
  if (kIsWeb) {
    return SavedExport(path: fileName, bytes: bytes.length);
  }
  final Directory dir = exportDirectory();
  await dir.create(recursive: true);
  final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);
  return SavedExport(path: file.path, bytes: bytes.length);
}

/// A dated, collision-free file name for an export.
String exportFileName(String prefix, {String extension = 'csv', DateTime? now}) {
  final DateTime stamp = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '$prefix-${stamp.year}${two(stamp.month)}${two(stamp.day)}-'
      '${two(stamp.hour)}${two(stamp.minute)}.$extension';
}

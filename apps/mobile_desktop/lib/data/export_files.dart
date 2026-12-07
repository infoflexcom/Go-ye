import 'dart:io';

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

/// Writes [content] as [fileName] and returns the file, creating directories.
Future<File> saveExport(String fileName, String content) async {
  final Directory dir = exportDirectory();
  await dir.create(recursive: true);
  final File file = File('${dir.path}${Platform.pathSeparator}$fileName');
  await file.writeAsString(content, flush: true);
  return file;
}

/// A dated, collision-free file name for an export.
String exportFileName(String prefix, {String extension = 'csv', DateTime? now}) {
  final DateTime stamp = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '$prefix-${stamp.year}${two(stamp.month)}${two(stamp.day)}-'
      '${two(stamp.hour)}${two(stamp.minute)}.$extension';
}

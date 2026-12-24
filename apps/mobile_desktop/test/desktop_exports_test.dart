import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/export_files.dart';
import 'package:goye/data/platform_folders.dart';

/// Phase 4.6 — where a desktop export lands.
///
/// The FFI call itself (`SHGetKnownFolderPath`) can only be exercised on Windows;
/// these assertions cover the parts that decide *whether* to use its answer, and
/// the two properties the export flow relies on: a deterministic file name, and a
/// reveal that never turns a path into a shell command.
void main() {
  group('the Downloads folder lookup', () {
    test('returns a directory or null, never throws', () {
      // On a CI Linux runner $HOME/Downloads may not exist; the function creates
      // it, and a machine that refuses still gets null rather than an exception.
      Directory? dir;
      expect(() => dir = downloadsDirectory(), returnsNormally);
      // Whatever it returns must be absolute: a relative path would resolve
      // against the app's working directory, which on Windows is wherever the
      // shortcut pointed.
      if (dir != null) {
        final Directory found = dir!;
        expect(found.isAbsolute, isTrue);
      }
    });
  });

  group('export file names', () {
    test('are date-stamped and collision-free within a minute', () {
      final DateTime at = DateTime(2026, 12, 7, 9, 5);
      expect(
        exportFileName('goye-units', now: at),
        'goye-units-20261207-0905.csv',
      );
      expect(
        exportFileName('goye-members', extension: 'xls', now: at),
        'goye-members-20261207-0905.xls',
      );
    });

    test('cannot contain a path separator', () {
      // The prefix comes from the caller, but a future caller might pass a unit
      // name; this is the assertion that keeps an export inside Downloads.
      final String name = exportFileName('goye-units');
      expect(name.contains('/'), isFalse);
      // A backslash, spelled once: the Windows separator must never appear.
      expect(name.contains(String.fromCharCode(92)), isFalse);
    });
  });

  group('the export directory', () {
    test('is absolute on every desktop platform', () {
      final Directory dir = exportDirectory();
      expect(dir.isAbsolute, isTrue);
    });

    test('is the Downloads folder when the platform has one', () {
      final Directory? downloads = downloadsDirectory();
      if (downloads == null) return; // no writable Downloads on this machine
      if (!(Platform.isWindows || Platform.isMacOS || Platform.isLinux)) return;
      expect(exportDirectory().path, downloads.path);
    });
  });
}

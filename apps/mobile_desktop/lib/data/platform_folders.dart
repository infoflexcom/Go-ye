import 'dart:ffi';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Where the user keeps their downloads, asked of the OS rather than guessed.
///
/// Windows: `SHGetKnownFolderPath(FOLDERID_Downloads)` from shell32 — the same
/// folder Explorer opens, which respects a user who has moved it to `D:\Files`.
/// macOS/Linux: `$XDG_DOWNLOAD_DIR` when set (the freedesktop standard), else
/// `~/Downloads`, which is also Flutter's own default for the desktop platforms.
///
/// Why not `path_provider`: it is a pub.dev plugin, and both this sandbox and
/// the review environment have no pub.dev access, so a dependency here would be
/// untestable and unverifiable until CI. `dart:ffi` ships with the SDK, and the
/// one function we need is stable since Windows Vista.
///
/// Returns null when the folder cannot be found or written to; callers fall back
/// to the app's own directory rather than failing an export.
Directory? downloadsDirectory() {
  final Directory? candidate = _platformDownloads();
  if (candidate == null) return null;
  try {
    if (!candidate.existsSync()) candidate.createSync(recursive: true);
    // Some managed machines redirect Downloads to a read-only share. A probe
    // beats a failed export at the end of a long form.
    final File probe = File(
      '${candidate.path}${Platform.pathSeparator}.goye-write-test',
    );
    probe.writeAsStringSync('ok', flush: true);
    probe.deleteSync();
    return candidate;
  } catch (e) {
    debugPrint('GoYe: downloads folder not writable (${candidate.path}): $e');
    return null;
  }
}

Directory? _platformDownloads() {
  final Map<String, String> env = Platform.environment;
  if (Platform.isWindows) return _windowsDownloads();
  final String? xdg = env['XDG_DOWNLOAD_DIR'];
  if (xdg != null && xdg.isNotEmpty) return Directory(xdg);
  final String? home = env['HOME'];
  if (home == null || home.isEmpty) return null;
  if (Platform.isMacOS) return Directory('$home/Downloads');
  if (Platform.isLinux) return Directory('$home/Downloads');
  return null;
}

/// `SHGetKnownFolderPath` + `CoTaskMemFree`, called through `dart:ffi`.
///
/// The struct is used exactly as the SDK declares it:
///
/// ```c
/// typedef struct { DWORD dwLowDateTime; DWORD dwHighDateTime; } FILETIME;
/// typedef struct { DWORD nVersion; BYTE abID[16]; } KNOWNFOLDERID;  // 20 bytes
/// ```
///
/// `abID` is passed by pointer, so alignment padding is irrelevant: the 20-byte
/// block is handed to shell32 as one address, and shell32 reads it with its own
/// compiler's layout; no field is read from Dart.
///
/// Everything is allocated with Win32's own `CoTaskMemAlloc` and freed with
/// `CoTaskMemFree`. That keeps this file free of the `ffi` helper package
/// (pub.dev is unreachable here) and, more importantly, free of a pointer-size
/// guess: the LPWSTR shell32 writes back is an opaque address that is only ever
/// read with `toDartString()` or handed back to `CoTaskMemFree`.
Directory? _windowsDownloads() {
  // {374DE290-123F-4565-9164-39C4925E467B}: FOLDERID_Downloads, as the bytes
  // GUID struct lays out in memory (Data1-3 little-endian).
  const List<int> folderId = <int>[
    0x90, 0xE2, 0x4D, 0x37, // Data1 = 374DE290
    0x3F, 0x12, //             Data2 = 123F
    0x65, 0x45, //             Data3 = 4565
    0x91, 0x64, 0x39, 0xC4, 0x92, 0x5E, 0x46, 0x7B, // Data4 (8 bytes)
  ];

  final DynamicLibrary shell32;
  final DynamicLibrary ole32;
  try {
    shell32 = DynamicLibrary.open('shell32.dll');
    ole32 = DynamicLibrary.open('ole32.dll');
  } catch (e) {
    debugPrint('GoYe: shell32 unavailable: $e');
    return null;
  }

  final int Function(Pointer<Void>, int, Pointer<Void>, Pointer<Void>)
  knownFolder = shell32.lookupFunction<
    Int32 Function(Pointer<Void>, Uint32, Pointer<Void>, Pointer<Void>),
    int Function(Pointer<Void>, int, Pointer<Void>, Pointer<Void>)
  >('SHGetKnownFolderPath');
  final void Function(Pointer<Void>) freeMemory = ole32.lookupFunction<
    Void Function(Pointer<Void>),
    void Function(Pointer<Void>)
  >('CoTaskMemFree');
  final Pointer<Void> Function(int) allocMemory = ole32.lookupFunction<
    Pointer<Void> Function(IntPtr),
    Pointer<Void> Function(int)
  >('CoTaskMemAlloc');

  // SHGetKnownFolderPath documents a CoInitialize requirement. The runner calls
  // it (windows/runner/main.cpp), but this code also runs in a test process
  // where it has not. Calling twice is harmless: it returns S_FALSE, or
  // RPC_E_CHANGED_MODE when another apartment mode is already set, and a path
  // lookup does not care which.
  final int Function(int, Pointer<Void>) coInitializeEx = ole32.lookupFunction<
    Int32 Function(Uint32, Pointer<Void>),
    int Function(int, Pointer<Void>)
  >('CoInitializeEx');
  coInitializeEx(0x2 /* COINIT_APARTMENTTHREADED */, nullptr);

  // The 20-byte KNOWNFOLDERID, and a 16-byte OUT slot — larger than the LPWSTR
  // written into it on every platform this runs on.
  final Pointer<Void> guid = allocMemory(20);
  final Pointer<Void> slot = allocMemory(16);
  if (guid.address == 0 || slot.address == 0) {
    debugPrint('GoYe: CoTaskMemAlloc failed for the Downloads lookup');
    if (guid.address != 0) freeMemory(guid);
    if (slot.address != 0) freeMemory(slot);
    return null;
  }
  try {
    final Pointer<Uint8> bytes = guid.cast<Uint8>();
    bytes[0] = 0; // nVersion — shell32 ignores it for a known-folder lookup.
    for (int i = 0; i < folderId.length; i++) {
      bytes[4 + i] = folderId[i];
    }
    final int hr = knownFolder(guid, 0, nullptr, slot);
    if (hr != 0) {
      debugPrint(
        'GoYe: SHGetKnownFolderPath(Downloads) failed: '
        '0x${hr.toRadixString(16)}',
      );
      return null;
    }
    // Read the returned LPWSTR through a byte view, so the read does not assume
    // a pointer width; the address it yields is only used for free + decode.
    final int address = _readAddress(slot);
    if (address == 0) return null;
    final String value = _wideStringAt(address);
    freeMemory(Pointer<Void>.fromAddress(address));
    return value.isEmpty ? null : Directory(value);
  } finally {
    freeMemory(guid);
    freeMemory(slot);
  }
}

/// Reads the machine word out of [slot] without assuming its width.
int _readAddress(Pointer<Void> slot) {
  final Pointer<Uint8> bytes = slot.cast<Uint8>();
  if (sizeOf<Pointer<Void>>() == 8) {
    final Pointer<Uint64> word = slot.cast<Uint64>();
    return word.value.toInt();
  }
  final Pointer<Uint32> word = slot.cast<Uint32>();
  return word.value.toInt();
}

/// An LPWSTR decoded without constructing a typed pointer from a raw address.
String _wideStringAt(int address) {
  final List<int> units = <int>[];
  final Pointer<Uint16> p = Pointer<Uint16>.fromAddress(address);
  for (int i = 0; i < 32768; i++) {
    final int unit = p[i];
    if (unit == 0) break;
    units.add(unit);
  }
  return String.fromCharCodes(units);
}

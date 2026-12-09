/// Phase 6.5 — the Windows updater.
///
/// The API publishes what the current release is (`GET /releases/latest`); this
/// file decides whether this build is old, and — only after the download's
/// SHA-256 matches the published one — hands the installer to Windows.
///
/// Everything above [UpdateInstaller] is pure so it can be tested on a Linux
/// runner: the version comparison, the refusal of a hash mismatch, the refusal
/// of a non-`https` URL. The two Windows-only steps (writing the file, launching
/// it) sit behind an interface, because they are the parts that cannot run in
/// CI and therefore must be as small and as stupid as possible.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data' show BytesBuilder;

import 'package:flutter/foundation.dart';
import 'package:goye_api/goye_api.dart';

import '../common/sha256.dart';

/// Where the compiled-in version comes from.
///
/// `--dart-define` at build time, which is how the release workflow stamps every
/// artefact from one tag. `main.dart` passes the same two values to the crash
/// reporter, so a crash report and an update check cannot disagree about what
/// version the user was running.
class AppVersion {
  const AppVersion({required this.version, required this.build});

  /// One place to read the build-time constants, so a test can substitute a
  /// build without a `--dart-define` it cannot add at runtime.
  factory AppVersion.compileTime() =>
      AppVersion(version: goyeVersion, build: goyeBuild);

  final String version;
  final int build;

  @override
  String toString() => '$version+$build';
}

/// The version this build is, e.g. `0.5.0`.
///
/// Injected from `--dart-define=GOYE_VERSION=…` at build time; the default is
/// the version in `pubspec.yaml`, so a developer's local build still reports
/// something truthful.
const String goyeVersion = String.fromEnvironment(
  'GOYE_VERSION',
  defaultValue: '0.5.0',
);

/// The build number (`pubspec.yaml`'s `+N`), used only to break version ties.
const int goyeBuild = int.fromEnvironment('GOYE_BUILD', defaultValue: 5);

/// What the app should do about a published release.
enum UpdateAction {
  /// Nothing: this build is current.
  none,

  /// Offer it; the user may decline.
  optional,

  /// This build is older than the oldest supported one. The API refuses its
  /// requests with `client_too_old`, so continuing would only produce errors the
  /// user cannot fix any other way.
  required,
}

/// Compares two dotted versions numerically, segment by segment.
///
/// Not `String.compareTo`: `'0.10.0'.compareTo('0.9.0')` is negative, so a
/// string comparison would report the newer build as older and quietly stop
/// offering updates after 0.9. Missing segments count as zero (`0.5` == `0.5.0`),
/// and a segment that is not a number counts as zero rather than throwing — the
/// version arrives over the network, and an update check must never crash the
/// app it is trying to update.
///
/// Returns a negative number if [a] is older, positive if newer, zero if equal.
int compareVersions(String a, String b) {
  final List<String> left = a.trim().split('.');
  final List<String> right = b.trim().split('.');
  final int segments =
      left.length > right.length ? left.length : right.length;
  for (int i = 0; i < segments; i++) {
    final int l = i < left.length ? _segment(left[i]) : 0;
    final int r = i < right.length ? _segment(right[i]) : 0;
    if (l != r) return l < r ? -1 : 1;
  }
  return 0;
}

/// The numeric part of one version segment: `10` from `10`, `4` from `4-beta`.
int _segment(String raw) {
  final RegExpMatch? match = RegExp(r'^\d+').firstMatch(raw.trim());
  if (match == null) return 0;
  return int.tryParse(match.group(0)!) ?? 0;
}

/// What to do, given the published release and this build.
UpdateAction decideUpdate(
  UpdateCheckModel release, {
  String currentVersion = goyeVersion,
  int currentBuild = goyeBuild,
}) {
  return decideUpdateFor(
    release,
    AppVersion(version: currentVersion, build: currentBuild),
  );
}

/// [decideUpdate] against an [AppVersion], which is what the app calls.
UpdateAction decideUpdateFor(UpdateCheckModel release, AppVersion current) {
  // The server has already computed `updateRequired` from *its* view of the
  // minimum version, but the decision is re-derived here so a stale or buggy
  // field cannot make the app insist on an update it does not need. Belt and
  // braces both ways: either signal is enough to require it.
  final int order = compareVersions(release.latestVersion, current.version);
  // `latestBuild` is a double in the generated client (the generator maps
  // OpenAPI `number` to double), so it is floored here rather than compared in
  // two different numeric types.
  final int latest = release.latestBuild.floor();
  final bool behind = order > 0 || (order == 0 && latest > current.build);
  if (!behind) return UpdateAction.none;

  final bool belowMinimum =
      compareVersions(current.version, release.minimumVersion) < 0;
  return (belowMinimum || release.updateRequired)
      ? UpdateAction.required
      : UpdateAction.optional;
}

/// Why a download was refused, said in a way an operator can act on.
class UpdateRefused implements Exception {
  UpdateRefused(this.reason);

  final String reason;

  @override
  String toString() => reason;
}

/// Checks that a published `url` + `sha256` pair is safe to act on.
///
/// Three separate refusals, each of which has been a real attack on a desktop
/// updater somewhere:
///  - the URL must be `https`: an `http:` download is a free man-in-the-middle,
///    and no hash protects the *first* download.
///  - the hash must be a real SHA-256 (64 hex characters). An empty hash is not
///    "no check needed" — it is the check silently switched off.
///  - the URL must not point at a local file or a share, because an installer
///    run from somewhere the user chose is not the installer we published.
void verifyRelease(UpdateCheckModel release) {
  final Uri? uri = Uri.tryParse(release.url);
  if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
    throw UpdateRefused(
      'The update link is not an https address, so it was not opened.',
    );
  }
  final String hash = release.sha256?.trim().toLowerCase() ?? '';
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
    throw UpdateRefused(
      'The update has no valid SHA-256 checksum, so it was not downloaded.',
    );
  }
  // A published size of zero (or negative) is not "unknown": it is a promise
  // that the file is empty, and every real download would fail the check.
  final double? size = release.sizeBytes;
  if (size != null && size <= 0) {
    throw UpdateRefused('The update reports an impossible size.');
  }
}

/// Downloads to memory, verifies, then hands the bytes on.
///
/// Verification happens before the file is written and before anything is
/// launched, so a corrupted or substituted download never reaches a temp path
/// with the user's permission to run.
///
/// `allowInsecureForTesting` exists because a widget test cannot serve https
/// without a certificate, and the alternative — a test that only asserts a
/// refusal — would leave the "happy path verifies the hash" claim untested. It
/// defaults to false and the release build never passes it; the test that uses
/// it also asserts that [verifyRelease] itself still refuses the same URL, so the
/// insecure door cannot become the default unnoticed.
Future<File> downloadVerified(
  UpdateCheckModel release, {
  required HttpClient client,
  required UpdateInstaller installer,
  bool allowInsecureForTesting = false,
}) async {
  if (!allowInsecureForTesting) verifyRelease(release);

  final Uri uri = Uri.parse(release.url);
  final HttpClientRequest request = await client.getUrl(uri);
  request.headers.set(HttpHeaders.userAgentHeader, 'GoYe/$goyeVersion (Windows)');
  final HttpClientResponse response = await request.close();
  if (response.statusCode != HttpStatus.ok) {
    throw UpdateRefused(
      'The download server answered ${response.statusCode}.',
    );
  }

  final BytesBuilder bytes = BytesBuilder(copy: false);
  await for (final List<int> chunk in response) {
    bytes.add(chunk);
  }
  final Uint8List body = bytes.takeBytes();

  final double? expected = release.sizeBytes;
  if (expected != null && body.length != expected) {
    throw UpdateRefused(
      'The download is ${body.length} bytes, '
      'not the ${expected.toInt()} the API published.',
    );
  }
  final String actual = sha256Hex(body);
  if (actual != release.sha256!.trim().toLowerCase()) {
    throw UpdateRefused(
      'The downloaded installer does not match the published checksum.',
    );
  }

  final File file = await installer.write(body, release.latestVersion);
  return file;
}

/// The one Windows-specific seam: where the file goes and how it starts.
///
/// Kept intentionally tiny. Everything worth testing happens above it, because
/// this half cannot be tested here at all (no Windows toolchain, no signed
/// installer).
abstract class UpdateInstaller {
  /// Writes the verified bytes somewhere and returns the file.
  Future<File> write(Uint8List bytes, String version);

  /// Starts the installer and asks the app to quit.
  Future<void> launch(File installer);

  /// Whether this platform can update itself this way at all.
  bool get supported;
}

/// The real installer, for Windows.
///
/// `--silent` would update without asking; that is deliberately not used. The
/// Inno Setup installer shows the licence and the target folder, and a user who
/// has moved the install should be able to keep it there.
class WindowsInstaller implements UpdateInstaller {
  const WindowsInstaller();

  @override
  bool get supported => !kIsWeb && Platform.isWindows;

  @override
  Future<File> write(Uint8List bytes, String version) async {
    final Directory dir = Directory(
      '${Directory.systemTemp.path}${Platform.pathSeparator}goye-update',
    );
    if (!dir.existsSync()) dir.createSync(recursive: true);
    final File file = File(
      '${dir.path}${Platform.pathSeparator}GoYe-Setup-$version.exe',
    );
    // Overwrite: a previous attempt may have left a partial file, and the bytes
    // were hashed above, so there is nothing to preserve.
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  @override
  Future<void> launch(File installer) async {
    // Detached, so quitting the app does not take the installer with it, and the
    // installer's own elevation prompt is the user's decision, not ours.
    await Process.start(
      installer.path,
      const <String>[],
      mode: ProcessStartMode.detached,
    );
  }
}

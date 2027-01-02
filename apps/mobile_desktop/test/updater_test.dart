import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/sha256.dart';
import 'package:goye/data/updater.dart';
import 'package:goye_api/goye_api.dart';

/// Phase 6.5 — the update check, which is the one piece of the Windows release
/// that can be wrong in a way nobody notices until a user is left on a version
/// the API refuses.
void main() {
  UpdateCheckModel release({
    String latestVersion = '0.5.0',
    double latestBuild = 5.0,
    String minimumVersion = '0.4.0',
    bool updateAvailable = true,
    bool updateRequired = false,
    String url = 'https://downloads.goye.ng/GoYe-Setup-0.5.0.exe',
    String? sha256 = _hex64,
    double? sizeBytes = 1024.0,
  }) => UpdateCheckModel(
    platform: 'windows',
    latestVersion: latestVersion,
    latestBuild: latestBuild,
    minimumVersion: minimumVersion,
    updateAvailable: updateAvailable,
    updateRequired: updateRequired,
    url: url,
    notes: 'Fixes the follow-up reminder.',
    publishedAt: '2026-12-01T00:00:00.000Z',
    sizeBytes: sizeBytes,
    sha256: sha256,
    checkedVersion: '0.4.0',
  );

  group('sha256', () {
    // The NIST vectors, so the one hand-written cryptographic primitive in the
    // app is not taken on trust.
    test('matches the published vectors', () {
      expect(
        sha256Hex(utf8.encode('')),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
      expect(
        sha256Hex(utf8.encode('abc')),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
      expect(
        sha256Hex(
          utf8.encode('The quick brown fox jumps over the lazy dog'),
        ),
        'd7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592',
      );
    });

    test('handles the padding boundary at 55 and 56 bytes', () {
      // 55 bytes still fits one block with the 0x80 and the length; 56 does not,
      // and a padding loop written as `<= 56` passes every short test and fails
      // here. This is the classic SHA-256 bug.
      expect(
        sha256Hex(List<int>.filled(55, 0x61)),
        _hashOf(List<String>.filled(55, 'a').join()),
      );
      expect(
        sha256Hex(List<int>.filled(56, 0x61)),
        _hashOf(List<String>.filled(56, 'a').join()),
      );
    });

    test('is stable across many blocks', () {
      expect(
        sha256Hex(List<int>.filled(1000, 0x61)),
        _hashOf(List<String>.filled(1000, 'a').join()),
      );
      // Bytes, not text: `String.fromCharCodes` over 0..255 produces code
      // points 128-255, which `utf8.encode` turns into two bytes each. Passing
      // that string to the reference hashed 382 bytes and compared it with the
      // 256-byte answer — a test bug, not a hash bug (production agreed with
      // `hashlib` on all three inputs).
      expect(
        sha256Hex(List<int>.generate(256, (int i) => i)),
        _referenceBytes(List<int>.generate(256, (int i) => i)),
      );
    });
  });

  group('version comparison', () {
    test('0.10.0 is newer than 0.9.0', () {
      // The bug this exists for: string ordering says the opposite, so every
      // update after 0.9 would be silently refused.
      expect(compareVersions('0.10.0', '0.9.0'), greaterThan(0));
      expect(compareVersions('0.9.0', '0.10.0'), lessThan(0));
    });

    test('missing segments count as zero', () {
      expect(compareVersions('0.5', '0.5.0'), 0);
      expect(compareVersions('0.5.1', '0.5'), greaterThan(0));
    });

    test('a pre-release suffix compares by its number', () {
      expect(compareVersions('0.5.0-beta', '0.5.0'), 0);
      expect(compareVersions('0.5.1-beta', '0.5.0'), greaterThan(0));
    });

    test('garbage does not throw', () {
      // The version arrives over the network; a check that crashes the app it is
      // meant to update is worse than no check.
      expect(() => compareVersions('', ''), returnsNormally);
      expect(compareVersions('not-a-version', '0.0.0'), 0);
      expect(compareVersions('x.y.z', '1.0.0'), lessThan(0));
    });
  });

  group('the decision', () {
    test('a current build does nothing', () {
      expect(
        decideUpdate(
          release(latestVersion: '0.5.0'),
          currentVersion: '0.5.0',
          currentBuild: 5,
        ),
        UpdateAction.none,
      );
    });

    test('a newer build is optional above the minimum', () {
      expect(
        decideUpdate(
          release(latestVersion: '0.5.1'),
          currentVersion: '0.5.0',
          currentBuild: 5,
        ),
        UpdateAction.optional,
      );
    });

    test('below the minimum it is required', () {
      expect(
        decideUpdate(
          release(latestVersion: '0.6.0', minimumVersion: '0.5.0'),
          currentVersion: '0.4.0',
          currentBuild: 4,
        ),
        UpdateAction.required,
      );
    });

    test('the API saying "required" wins even when this build disagrees', () {
      // The server knows things the client does not (a migration that broke an
      // old payload). A client that second-guesses `updateRequired` down to
      // "optional" leaves the user in a broken app by choice.
      expect(
        decideUpdate(
          release(latestVersion: '0.5.0', updateRequired: true),
          currentVersion: '0.5.0',
          currentBuild: 4,
        ),
        UpdateAction.required,
      );
    });

    test('a build-number bump alone is an update', () {
      expect(
        decideUpdate(
          release(latestVersion: '0.5.0', latestBuild: 6.0),
          currentVersion: '0.5.0',
          currentBuild: 5,
        ),
        UpdateAction.optional,
      );
    });
  });

  group('what may be downloaded', () {
    test('refuses a plain http link', () {
      expect(
        () => verifyRelease(release(url: 'http://downloads.goye.ng/x.exe')),
        throwsA(isA<UpdateRefused>()),
      );
    });

    test('refuses a file or share path', () {
      expect(
        () => verifyRelease(release(url: 'file:///C:/temp/x.exe')),
        throwsA(isA<UpdateRefused>()),
      );
    });

    test('refuses a missing or malformed checksum', () {
      // An absent hash is not "no check needed" — it is the check switched off.
      for (final String? hash in <String?>[null, '', 'abc', _hex64.substring(1)]) {
        expect(
          () => verifyRelease(release(sha256: hash)),
          throwsA(isA<UpdateRefused>()),
          reason: 'hash $hash must be refused',
        );
      }
    });

    test('accepts an https link with a real checksum', () {
      expect(() => verifyRelease(release()), returnsNormally);
    });
  });

  group('downloadVerified', () {
    late HttpServer server;
    late HttpClient client;
    late _RecordingInstaller installer;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      client = HttpClient();
      installer = _RecordingInstaller();
    });

    tearDown(() async {
      client.close(force: true);
      await server.close(force: true);
    });

    /// Serves [body] and returns a release pointing at it, with the real hash.
    Future<UpdateCheckModel> serve(List<int> body, {String? hash}) async {
      server.listen((HttpRequest request) async {
        request.response
          ..statusCode = 200
          ..add(body);
        await request.response.close();
      });
      return release(
        url: 'http://${server.address.address}:${server.port}/x.exe',
        sha256: hash ?? sha256Hex(body),
        sizeBytes: body.length.toDouble(),
      );
    }

    test('writes the file only after the hash matches', () async {
      final List<int> body = utf8.encode('installer bytes');
      final UpdateCheckModel rel = await serve(body);

      await downloadVerified(
        rel,
        client: client,
        installer: installer,
        allowInsecureForTesting: true,
      );

      expect(installer.written, body);
      expect(installer.version, '0.5.0');
    });

    test('writes nothing when the bytes do not match the published hash', () async {
      // The whole point of the check: a substituted installer must not reach a
      // path the app is about to run.
      final UpdateCheckModel rel = await serve(
        utf8.encode('installer bytes'),
        hash: _hex64,
      );

      await expectLater(
        downloadVerified(
          rel,
          client: client,
          installer: installer,
          allowInsecureForTesting: true,
        ),
        throwsA(isA<UpdateRefused>()),
      );
      expect(installer.written, isNull);
    });

    test('the insecure door is shut unless a test opens it', () async {
      // The flag above must never leak into the product: the same http URL that
      // the test above accepts is refused here by the default path.
      final UpdateCheckModel rel = await serve(utf8.encode('installer bytes'));
      await expectLater(
        downloadVerified(rel, client: client, installer: installer),
        throwsA(isA<UpdateRefused>()),
        reason: 'plain http must be refused by default',
      );
      expect(installer.written, isNull);
    });

    test('refuses a short download rather than trusting it', () async {
      final List<int> body = utf8.encode('installer bytes');
      server.listen((HttpRequest request) async {
        // 3 bytes fewer than promised, a truncated transfer.
        request.response.add(body.sublist(0, body.length - 3));
        await request.response.close();
      });
      final UpdateCheckModel rel = release(
        url: 'http://${server.address.address}:${server.port}/x.exe',
        sha256: sha256Hex(body),
        sizeBytes: body.length.toDouble(),
      );

      await expectLater(
        downloadVerified(
          rel,
          client: client,
          installer: installer,
          allowInsecureForTesting: true,
        ),
        throwsA(isA<UpdateRefused>()),
      );
      expect(installer.written, isNull);
    });

    test('a 404 is reported, not retried forever', () async {
      server.listen((HttpRequest request) async {
        request.response.statusCode = 404;
        await request.response.close();
      });
      final UpdateCheckModel rel = release(
        url: 'http://${server.address.address}:${server.port}/x.exe',
      );
      await expectLater(
        downloadVerified(
          rel,
          client: client,
          installer: installer,
          allowInsecureForTesting: true,
        ),
        throwsA(isA<UpdateRefused>()),
      );
    });
  });

  group('the installer seam', () {
    test('the fake reports what it was given', () async {
      // Keeps the seam honest: if the interface changes, this fails rather than
      // the Windows path failing on a machine nobody tests on.
      final _RecordingInstaller installer = _RecordingInstaller();
      expect(installer.supported, isTrue);
      await installer.write(Uint8List.fromList(<int>[1, 2, 3]), '1.0.0');
      expect(installer.written, <int>[1, 2, 3]);
    });
  });
}

const String _hex64 =
    '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';

/// A reference implementation supplied by the test, so a regression in
/// [sha256Hex] cannot be "fixed" by also changing the expectation.
String _hashOf(String text) => _reference(utf8.encode(text));

/// The reference for byte input. Separate from [_hashOf] so a test that means
/// bytes cannot accidentally mean text.
String _referenceBytes(List<int> bytes) => _reference(List<int>.of(bytes));

/// Independent SHA-256 over ASCII, written differently on purpose (padding via
/// a length calculation rather than a loop).
String _reference(List<int> bytes) {
  const List<int> k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];
  int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;
  final List<int> h = <int>[
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
  ];
  final int bitLength = bytes.length * 8;
  final int padded = (((bytes.length + 9) + 63) ~/ 64) * 64;
  final List<int> m = List<int>.filled(padded, 0);
  m.setRange(0, bytes.length, bytes);
  m[bytes.length] = 0x80;
  for (int i = 0; i < 8; i++) {
    m[padded - 1 - i] = (bitLength >> (i * 8)) & 0xff;
  }
  final List<int> w = List<int>.filled(64, 0);
  for (int chunk = 0; chunk < padded; chunk += 64) {
    for (int i = 0; i < 16; i++) {
      final int j = chunk + i * 4;
      w[i] = (m[j] << 24) | (m[j + 1] << 16) | (m[j + 2] << 8) | m[j + 3];
    }
    for (int i = 16; i < 64; i++) {
      final int s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
      final int s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }
    int a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6];
    int hh = h[7];
    for (int i = 0; i < 64; i++) {
      final int t1 =
          (hh + (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) + ((e & f) ^ (~e & g)) + k[i] + w[i]) &
          0xffffffff;
      final int t2 =
          ((rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c))) &
          0xffffffff;
      hh = g; g = f; f = e; e = (d + t1) & 0xffffffff;
      d = c; c = b; b = a; a = (t1 + t2) & 0xffffffff;
    }
    final List<int> add = <int>[a, b, c, d, e, f, g, hh];
    for (int i = 0; i < 8; i++) {
      h[i] = (h[i] + add[i]) & 0xffffffff;
    }
  }
  return h.map((int x) => x.toRadixString(16).padLeft(8, '0')).join();
}

/// Stands in for the Windows half: records instead of writing or launching.
class _RecordingInstaller implements UpdateInstaller {
  List<int>? written;
  String? version;
  File? launched;

  @override
  bool get supported => true;

  @override
  Future<File> write(Uint8List bytes, String version) async {
    written = List<int>.from(bytes);
    this.version = version;
    // Never created: the test asserts the bytes, not the disk.
    return File('/dev/null/goye-$version.exe');
  }

  @override
  Future<void> launch(File installer) async {
    launched = installer;
  }
}

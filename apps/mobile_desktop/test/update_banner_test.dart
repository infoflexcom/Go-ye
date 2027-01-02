import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/data/update_check.dart';
import 'package:goye/data/updater.dart' show goyeBuild, goyeVersion;
import 'package:goye/theme/app_theme.dart';
import 'package:goye_api/goye_api.dart';

import 'support/expect_text.dart';
import 'support/fake_api.dart';

/// Phase 6.5 — the banner inside the shell.
///
/// The rule under test is the one that matters in the field: an update the API
/// *requires* cannot be dismissed, because the API will refuse every request from
/// that build anyway. A dismissible banner there would leave a user in an app
/// where every screen fails and nothing explains why.
void main() {
  const Strings en = Strings(GoYeLanguage.en);

  // These fixtures must stay AHEAD of the app's own version, or an "update
  // available" payload describes a build the app already is and the banner
  // correctly does not appear. When the version was bumped 0.5.0 -> 0.8.0 this
  // fixture stopped being ahead and three tests failed, which is the test doing
  // its job: the comment below on `goyeVersion` warns about exactly this.
  Map<String, Object?> payload({
    String latestVersion = '0.9.0',
    double latestBuild = 9,
    String minimumVersion = '0.4.0',
    bool updateRequired = false,
  }) => <String, Object?>{
    'platform': 'windows',
    'latestVersion': latestVersion,
    'latestBuild': latestBuild,
    'minimumVersion': minimumVersion,
    'updateAvailable': true,
    'updateRequired': updateRequired,
    'url': 'https://downloads.goye.ng/GoYe-Setup-0.6.0.exe',
    'notes': 'Pilot follow-up.',
    'publishedAt': '2026-12-01T00:00:00.000Z',
    'sizeBytes': 48000000,
    'sha256': 'a' * 64,
    // What this test binary reports as its own version: `goyeVersion` /
    // goyeBuild in `data/updater.dart`. Kept in step by hand, and
    // `tools/check_version.py` guards the Dart constant those are read from.
    'checkedVersion': goyeVersion,
    'checkedBuild': goyeBuild,
  };

  Future<void> pump(
    WidgetTester tester, {
    Map<String, Object?>? release,
    int status = 200,
  }) async {
    final FakeTransport transport = FakeTransport(
      // Only the update route exists: every other call would 404, which is why
      // the banner must never need one to render.
      <String, Object? Function(ApiRequest)>{
        if (release != null)
          'GET /releases/latest': (ApiRequest _) {
            if (status >= 400) {
              throw ApiException(statusCode: status, message: 'no releases');
            }
            return release;
          },
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(),
        child: MaterialApp(
          theme: GoYeTheme.light(),
          home: const Scaffold(body: UpdateBanner()),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a current build shows nothing at all', (WidgetTester tester) async {
    // The version this test binary reports. If someone bumps `goyeVersion`
    // without bumping this, the test says so rather than passing by accident.
    await pump(
      tester,
      release: payload(latestVersion: goyeVersion, latestBuild: goyeBuild.toDouble()),
    );
    expect(find.byKey(UpdateBanner.bannerKey), findsNothing);
  });

  testWidgets('an optional update offers a button and a way to postpone', (
    WidgetTester tester,
  ) async {
    await pump(tester, release: payload());
    expect(find.byKey(UpdateBanner.bannerKey), findsOneWidget);
    expectText(en.get('updateAvailable'));
    expect(find.byKey(UpdateBanner.actionKey), findsOneWidget);
    expect(find.byKey(UpdateBanner.laterKey), findsOneWidget);
  });

  testWidgets('postponing removes the banner for this session', (
    WidgetTester tester,
  ) async {
    await pump(tester, release: payload());
    await tester.tap(find.byKey(UpdateBanner.laterKey));
    await tester.pumpAndSettle();
    expect(find.byKey(UpdateBanner.bannerKey), findsNothing);
  });

  testWidgets('a required update cannot be dismissed', (
    WidgetTester tester,
  ) async {
    await pump(
      tester,
      release: payload(minimumVersion: '0.9.0', updateRequired: true),
    );
    expect(find.byKey(UpdateBanner.bannerKey), findsOneWidget);
    expectText(en.get('updateRequired'));
    // No close button at all — not a disabled one, which reads as a broken app.
    expect(find.byKey(UpdateBanner.laterKey), findsNothing);
  });

  testWidgets('a failed check is silent, not an error the user must read', (
    WidgetTester tester,
  ) async {
    // During a pilot the endpoint may not be published yet. An app that shows a
    // banner saying "update check failed" on every launch is worse than one that
    // says nothing.
    await pump(tester, release: payload(), status: 500);
    expect(find.byKey(UpdateBanner.bannerKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no response at all is silent too', (WidgetTester tester) async {
    await pump(tester);
    expect(find.byKey(UpdateBanner.bannerKey), findsNothing);
    expect(tester.takeException(), isNull);
  });

  group('currentPlatform', () {
    test('names one of the three platforms the API publishes', () {
      // A test runner is neither Android nor iOS, so this is the desktop branch.
      // The assertion is about the contract, not the host: the API rejects any
      // other value with a 400, and a client that sent "linux" would never see an
      // update at all.
      expect(currentPlatform(), anyOf('android', 'ios', 'windows'));
    });
  });
}

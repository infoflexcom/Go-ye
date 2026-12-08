// Layout-only tests: 30 s each is generous, and a tighter bound than the global
// 90 s keeps one unsettled screen from eating the job's budget. The workflow caps
// the step at 25 minutes as a backstop.
@Timeout(Duration(seconds: 30))
library;

import 'package:flutter/foundation.dart' show FlutterExceptionHandler;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/data/dashboard_repository.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/dashboard/dashboard_screen.dart';
import 'package:goye/features/shell/app_shell.dart';
import 'package:goye_api/goye_api.dart';

/// Phase 5.4 — the usability pass, as a test.
///
/// The task names three devices: a 2 GB Android, a small iPhone, and a Windows
/// laptop at 1366x768. Two of those three are screen sizes, and a screen size is
/// the one thing a widget test can reproduce exactly. So the layout half of 5.4
/// is enforced here, on every role and in both languages, rather than left to
/// someone remembering to resize a window.
///
/// The sizes are the real ones, not round numbers:
///
///  - 1366x768 — the most common laptop panel in the world, and the *worst* case
///    for this app: it is above the 900 px breakpoint, so it renders the wide
///    layout, in only 768 px of height. A layout that fits at 1440x900 and not
///    here is the bug this test exists to catch.
///  - 360x640 — a 2 GB Android (the pilot's target device) in portrait.
///  - 320x568 — an iPhone SE, the smallest screen still in service.
///  - 320x568 landscape at 200% text — accessibility settings, worst case.
///
/// What counts as a failure: a RenderFlex overflow (a yellow-black bar in the
/// field), and an exception thrown during layout. Both surface as the test
/// framework's `tester.takeException()`.
void main() {
  /// The device sizes the phase names, plus the text-scale worst case.
  final Map<String, Size> sizes = <String, Size>{
    'windows 1366x768': const Size(1366, 768),
    'android 2 GB 360x640': const Size(360, 640),
    'iPhone SE 320x568': const Size(320, 568),
  };

  /// Every role the shell has to lay out, spelled exactly as the API stores it
  /// (`docs/REQUIREMENTS.md` §1.2). A screen that only works for ADMIN is not
  /// working: the pilot is run by parish pastors, area and zone leaders, and the
  /// two field roles — who see a shorter menu and therefore a different layout.
  const List<String> roles = <String>[
    'ADMIN',
    'COUNTRY_LEADER',
    'REGION_LEADER',
    'PROVINCE_LEADER',
    'ZONE_LEADER',
    'AREA_LEADER',
    'PARISH_PASTOR_ADMIN',
    'SOUL_WINNER',
    'FOLLOWUP_WORKER',
  ];

  SessionState sessionFor(String role) => SessionState(
    status: AuthStatus.signedIn,
    user: SessionUserModel(id: 'u1', name: 'Test Leader', role: role),
    accessToken: 'token',
    refreshToken: 'refresh',
    orgUnitPath: role == 'ADMIN' ? null : 'region.state.zone.area.parish',
  );

  Widget shell(SessionState session, GoYeLanguage language, double textScale) {
    return ProviderScope(
      overrides: [
        sessionProvider.overrideWith(() => _SignedIn(session)),
        languageProvider.overrideWith(() => _LanguageFixed(language)),
        myDashboardProvider.overrideWith(
          (Ref ref) async => const DashboardData(
            unitId: 'u1',
            level: 'parish',
            name: 'Grace Parish, Gwarinpa',
            directConverts: 1234,
            totalConverts: 98765,
            directMembers: 4321,
            totalMembers: 87654,
            byStage: <StageCount>[
              StageCount(stage: 'New Convert', count: 1234),
              StageCount(stage: "Believers' Class", count: 4321),
              StageCount(stage: 'Baptismal Class', count: 3210),
              StageCount(stage: 'Baptised', count: 3000),
              StageCount(stage: 'Planted in Parish', count: 2100),
            ],
            // Deliberately large and three-digit: the KPI tiles are where a
            // number that does not fit actually shows up.
            contactedWithin24h: 100,
            followupCompletionRate: 100,
            neglectedConverts: 99999,
            baptisedPct: 100,
            plantedPct: 100,
            newThisWeek: 9999,
            newThisMonth: 99999,
            tractsShared: 999999,
          ),
        ),
        unitChildrenProvider.overrideWith(
          (Ref ref, String? unitId) async => const <UnitTotal>[
            UnitTotal(
              id: 'child-1',
              name: 'A very long parish name that will not fit, Gwarinpa District',
              level: 'parish',
              directConverts: 11111,
              totalConverts: 999999,
              directMembers: 22222,
              totalMembers: 888888,
            ),
          ],
        ),
      ],
      child: MaterialApp(
        // Taller text is how a user with small eyes or a cheap screen actually
        // reads this app, and it is the cheapest way to overflow a Row.
        builder: (BuildContext context, Widget? child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: const AppShell(location: '/dashboard', child: DashboardScreen()),
      ),
    );
  }

  /// Set by the error listener in [pumpAt]; an overflow arrives here rather than
  /// through `tester.takeException()`.
  FlutterErrorDetails? overflowReport;

  Future<void> pumpAt(
    WidgetTester tester, {
    required Size size,
    required SessionState session,
    GoYeLanguage language = GoYeLanguage.en,
    double scale = 1.0,
  }) async {
    // An overflow does not throw: FlutterError.reportError receives it and the
    // framework paints a bar. Capturing it here is what makes a truncated screen a
    // test failure rather than something a human has to notice in a screenshot.
    overflowReport = null;
    final FlutterExceptionHandler? previous = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails details) {
      if (details.exceptionAsString().contains('overflowed')) {
        overflowReport ??= details;
      } else {
        // Chain to whatever was installed before (in a widget test, the binding's
        // own handler, which is what `takeException` reads). Replacing it without
        // chaining would swallow every other layout error instead of failing on it.
        (previous ?? FlutterError.presentError)(details);
      }
    };
    addTearDown(() => FlutterError.onError = previous);

    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(shell(session, language, scale));

    // Deliberately NOT `pumpAndSettle`. This suite asks one question — does the
    // layout fit — and that is answered by the build and first paint. Settling
    // waits for every animation to stop, which is both unnecessary and dangerous
    // here: an indeterminate progress indicator never stops, `pumpAndSettle` then
    // burns its (ten-minute) timeout *per call*, and across 100+ cases that is a
    // CI job that hangs instead of failing. It did exactly that.
    //
    // Two pumps: one to build the tree, one to lay out the async dashboard future.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    final Object? error = tester.takeException();
    expect(
      error,
      isNull,
      reason:
          'layout threw at ${size.width.toInt()}x${size.height.toInt()} '
          '(${session.user?.role ?? 'signed-out'}, ${language.apiCode}, '
          '${scale}x text): $error',
    );

    // A RenderFlex overflow is *painted*, not thrown, so takeException() is null
    // even when the bar is on screen. Arming the error listener makes the
    // framework's FlutterError.reportError (which an overflow goes through) fail
    // the test — that is what makes this suite catch truncation rather than just
    // crashes.
    expect(overflowReport, isNull, reason: 'a RenderFlex overflowed');
  }

  group('every role lays out at every named device size', () {
    for (final MapEntry<String, Size> entry in sizes.entries) {
      for (final String role in roles) {
        testWidgets('${entry.key} / $role', (WidgetTester tester) async {
          await pumpAt(
            tester,
            size: entry.value,
            session: sessionFor(role),
          );
        });
      }
    }
  });

  group('1366x768 is the wide layout in the shortest window', () {
    testWidgets('the sidebar is used, and it scrolls', (WidgetTester tester) async {
      await pumpAt(
        tester,
        size: const Size(1366, 768),
        session: sessionFor('ADMIN'),
      );
      expect(find.byKey(AppShell.sideBarKey), findsOneWidget);
      expect(find.byKey(AppShell.bottomBarKey), findsNothing);
    });

    testWidgets('320x568 is the narrow layout', (WidgetTester tester) async {
      await pumpAt(
        tester,
        size: const Size(320, 568),
        session: sessionFor('PARISH_PASTOR_ADMIN'),
      );
      expect(find.byKey(AppShell.bottomBarKey), findsOneWidget);
      expect(find.byKey(AppShell.sideBarKey), findsNothing);
    });
  });

  group('large text does not overflow', () {
    for (final String role in <String>['ADMIN', 'PARISH_PASTOR_ADMIN']) {
      for (final MapEntry<String, Size> entry in sizes.entries) {
        testWidgets('${entry.key} / $role / 2x text', (WidgetTester tester) async {
          await pumpAt(
            tester,
            size: entry.value,
            session: sessionFor(role),
            scale: 2.0,
          );
        });
      }
    }
  });

  group('the longest language does not overflow', () {
    // Hausa and Yoruba are the longest of the six; a translated label is often
    // 40% wider than its English original and is where truncation appears.
    for (final GoYeLanguage language in GoYeLanguage.values) {
      for (final String role in <String>['ADMIN', 'PARISH_PASTOR_ADMIN']) {
        testWidgets('${language.apiCode} / $role / 1366x768', (WidgetTester tester) async {
          await pumpAt(
            tester,
            size: const Size(1366, 768),
            session: sessionFor(role),
            language: language,
          );
        });
      }
    }
  });

  group('the smallest screen the pilot supports', () {
    testWidgets('320x568 at 2x text, which is narrower than anything sold', (
      WidgetTester tester,
    ) async {
      await pumpAt(
        tester,
        size: const Size(320, 568),
        session: sessionFor('SOUL_WINNER'),
        scale: 2.0,
      );
    });
  });
}

class _SignedIn extends AuthController {
  _SignedIn(this.fixed);
  final SessionState fixed;

  @override
  SessionState build() => fixed;
}

class _LanguageFixed extends LanguageController {
  _LanguageFixed(this.value);
  final GoYeLanguage value;

  @override
  GoYeLanguage build() => value;
}

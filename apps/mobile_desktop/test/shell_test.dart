import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/data/dashboard_repository.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/auth/login_screen.dart';
import 'package:goye/features/dashboard/dashboard_screen.dart';
import 'package:goye/features/shell/app_shell.dart';
import 'package:goye/router/app_router.dart';
import 'package:go_router/go_router.dart';
import 'package:goye_api/goye_api.dart';

/// A session that is already signed in, so a widget test can render the shell
/// without a network round trip.
class _SignedIn extends AuthController {
  _SignedIn(this.fixed);

  final SessionState fixed;

  @override
  SessionState build() => fixed;
}

SessionState _session({String role = 'ADMIN'}) => SessionState(
  status: AuthStatus.signedIn,
  user: SessionUserModel(id: 'u1', name: 'Test Leader', role: role),
  accessToken: 'token',
  refreshToken: 'refresh',
  orgUnitPath: role == 'ADMIN' ? null : 'a.b.c',
);

Widget _shell({
  required SessionState session,
  GoYeLanguage language = GoYeLanguage.en,
}) {
  return ProviderScope(
    overrides: [
      sessionProvider.overrideWith(() => _SignedIn(session)),
      languageProvider.overrideWith(() => _LanguageFixed(language)),
      // The dashboard reads one payload for every KPI, so a single override
      // covers the scope card, the tiles and the funnel.
      myDashboardProvider.overrideWith(
        (Ref ref) async => const DashboardData(
          unitId: 'u1',
          level: 'parish',
          name: 'Grace Parish',
          directConverts: 3,
          totalConverts: 16,
          directMembers: 1,
          totalMembers: 9,
          byStage: <StageCount>[
            StageCount(stage: 'New Convert', count: 3),
            StageCount(stage: "Believers' Class", count: 4),
            StageCount(stage: 'Baptismal Class', count: 3),
            StageCount(stage: 'Baptised', count: 3),
            StageCount(stage: 'Planted in Parish', count: 3),
          ],
          contactedWithin24h: 80,
          followupCompletionRate: 75,
          neglectedConverts: 1,
          baptisedPct: 40,
          plantedPct: 20,
          newThisWeek: 2,
          newThisMonth: 7,
          tractsShared: 5,
        ),
      ),
      unitChildrenProvider.overrideWith(
        (Ref ref, String? unitId) async => const <UnitTotal>[],
      ),
      unitDescendantsProvider.overrideWith(
        (Ref ref, String? unitId) async => const <UnitTotal>[],
      ),
    ],
    child: MaterialApp(
      // The window size is set per test through `tester.view`, which is how the
      // responsive shell is actually exercised.
      home: const AppShell(location: '/dashboard', child: DashboardScreen()),
    ),
  );
}

/// Pumps the shell inside a window of [width] logical pixels.
Future<void> pumpShell(
  WidgetTester tester, {
  required SessionState session,
  GoYeLanguage language = GoYeLanguage.en,
  double width = 1400,
  double height = 900,
}) async {
  tester.view.physicalSize = Size(width, height);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_shell(session: session, language: language));
  await tester.pumpAndSettle();
}

/// A catalogue for an assertion that needs the exact word the UI drew.
Strings stringsFor(String tag) => Strings(GoYeLanguage.fromApiCode(tag));

/// A language the switcher starts on, without touching the store.
class _LanguageFixed extends LanguageController {
  _LanguageFixed(this.value);
  final GoYeLanguage value;

  @override
  GoYeLanguage build() => value;
}

void main() {
  testWidgets('desktop window renders the sidebar, not the bottom bar', (
    tester,
  ) async {
    await pumpShell(tester, session: _session());

    expect(find.byKey(AppShell.sideBarKey), findsOneWidget);
    expect(find.byKey(AppShell.bottomBarKey), findsNothing);
  });

  testWidgets('phone window renders the bottom bar, not the sidebar', (
    tester,
  ) async {
    await pumpShell(tester, session: _session(), width: 420);

    expect(find.byKey(AppShell.bottomBarKey), findsOneWidget);
    expect(find.byKey(AppShell.sideBarKey), findsNothing);
  });

  testWidgets('help is reachable on the desktop sidebar for every role', (
    tester,
  ) async {
    for (final String role in <String>['ADMIN', 'PARISH_PASTOR_ADMIN']) {
      await pumpShell(tester, session: _session(role: role));
      expect(
        find.byKey(const Key('shell-help-sidebar')),
        findsOneWidget,
        reason: '$role could not reach Help & Support',
      );
    }
  });

  testWidgets('help is in the phone overflow sheet, even with an empty overflow', (
    tester,
  ) async {
    // Parish has no units destination, so its overflow can be short; help must
    // still be there. Tapping "More" is how a phone user finds it.
    await pumpShell(
      tester,
      session: _session(role: 'PARISH_PASTOR_ADMIN'),
      width: 420,
    );
    await tester.tap(find.text(stringsFor('en').get('more')).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('shell-help')), findsOneWidget);
  });

  testWidgets('the dashboard shows the signed-in identity and scope', (
    tester,
  ) async {
    await pumpShell(
      tester,
      session: _session(role: 'PARISH_PASTOR_ADMIN'),
      width: 420,
    );

    expect(find.byKey(DashboardScreen.scopeCardKey), findsOneWidget);
    expect(find.text('Test Leader'), findsOneWidget);
    // Believers see the subtree rule spelled out, not a vague "restricted".
    expect(
      find.textContaining('never a sibling or a parent'),
      findsOneWidget,
    );
  });

  testWidgets('own and rolled-up totals are both shown', (tester) async {
    await pumpShell(tester, session: _session());

    expect(find.text('3'), findsWidgets); // own converts
    expect(find.text('16'), findsOneWidget); // converts with everything below
    expect(find.text('1'), findsWidgets); // own members
    expect(find.text('9'), findsOneWidget); // members with everything below
    expect(find.text('Converts (with below)'), findsOneWidget);
  });

  testWidgets('the language switcher re-renders the shell', (tester) async {
    await pumpShell(tester, session: _session(), language: GoYeLanguage.fr);

    // French label for dashboard comes from the Strings table.
    // French label for dashboard comes from the Strings table, not from
    // Flutter's own Material translations.
    expect(find.text('Tableau de bord'), findsWidgets);
    expect(find.text('Dashboard'), findsNothing);
  });

  testWidgets('a signed-out session cannot reach the dashboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(
            () => _SignedIn(const SessionState.signedOut()),
          ),
        ],
        child: Consumer(
          builder: (BuildContext context, WidgetRef ref, Widget? _) {
            final GoRouter router = ref.watch(appRouterProvider);
            return MaterialApp.router(routerConfig: router);
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byKey(LoginScreen.emailFieldKey), findsNothing);
    // Phone OTP is the default door.
    expect(find.byKey(LoginScreen.phoneFieldKey), findsOneWidget);
  });

  testWidgets('the admin login door shows email and password', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProviderScope(
          overrides: [
            sessionProvider.overrideWith(
              () => _SignedIn(const SessionState.signedOut()),
            ),
          ],
          child: const LoginScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Admin'));
    await tester.pumpAndSettle();

    expect(find.byKey(LoginScreen.emailFieldKey), findsOneWidget);
    expect(find.byKey(LoginScreen.passwordFieldKey), findsOneWidget);
  });

  test('roles map to the level they may create beneath them', () {
    expect(_session(role: 'COUNTRY_LEADER').creatableChildLevel, 'region');
    expect(_session(role: 'AREA_LEADER').creatableChildLevel, 'parish');
    // A parish is the bottom of the hierarchy: there is nothing beneath it.
    expect(_session(role: 'PARISH_PASTOR_ADMIN').creatableChildLevel, isNull);
    expect(_session(role: 'ADMIN').governedLevel, isNull);
  });

  test('language codes round-trip with the API', () {
    // The API stores names, a saved preference may hold a BCP-47 tag, and both
    // have to resolve: 'fr' used to fall through to English.
    expect(GoYeLanguage.fromApiCode('Yoruba'), GoYeLanguage.yo);
    expect(GoYeLanguage.fromApiCode('fr'), GoYeLanguage.fr);
    expect(GoYeLanguage.fromApiCode('FR'), GoYeLanguage.fr);
    expect(GoYeLanguage.fromApiCode('yo'), GoYeLanguage.yo);
    expect(GoYeLanguage.fromApiCode('Pidgin'), GoYeLanguage.pcm);
    expect(GoYeLanguage.fromApiCode(null), GoYeLanguage.en);
    expect(GoYeLanguage.pcm.apiCode, 'Pidgin');
    // Only English and French have framework translations; the others fall back
    // for Material strings while our own table still renders their words.
    expect(GoYeLanguage.fr.materialLocaleTag, 'fr');
    expect(GoYeLanguage.yo.materialLocaleTag, 'en');
    expect(GoYeLanguage.ig.tag, 'ig');
  });
}

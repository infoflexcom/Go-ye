import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/dashboard_repository.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/auth/change_password_screen.dart';
import 'package:goye/features/dashboard/dashboard_screen.dart';
import 'package:goye/features/help/tour_seen.dart';
import 'package:goye/features/shell/app_shell.dart';
import 'package:goye/router/app_router.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// Phase 6.2 — the redirect, not the form.
///
/// A restricted account holds a working token, so nothing but this redirect
/// stops a data screen from mounting and then failing every call with 403. That
/// makes it exactly the sort of code that stops firing the day a route is added,
/// and the sort of code that produces no error when it does.
///
/// Phase 7.1: marks the tour seen for one user id, so the router does not offer
/// it and these assertions reach the shell they are about.
class _TourSeen extends TourSeenController {
  _TourSeen(this.userId);

  final String? userId;

  @override
  Set<String> build() => userId == null ? <String>{} : <String>{userId!};
}

class _FixedSession extends AuthController {
  _FixedSession(this.fixed);

  final SessionState fixed;

  @override
  SessionState build() => fixed;
}

SessionState _restricted() => SessionState(
  status: AuthStatus.mustChangePassword,
  user: const SessionUserModel(id: 'u1', name: 'First Admin', role: 'ADMIN'),
  accessToken: 'restricted',
  refreshToken: 'restricted-refresh',
);

SessionState _signedIn() => SessionState(
  status: AuthStatus.signedIn,
  user: const SessionUserModel(id: 'u1', name: 'Test Leader', role: 'ADMIN'),
  accessToken: 'token',
  refreshToken: 'refresh',
);

/// A dashboard payload, so the signed-in case renders a real screen rather than
/// an error card that would hide a wrong redirect behind a spinner.
const DashboardData _payload = DashboardData(
  unitId: 'u1',
  level: 'country',
  name: 'Go-Ye Nigeria',
  directConverts: 3,
  totalConverts: 16,
  directMembers: 1,
  totalMembers: 9,
  byStage: <StageCount>[
    StageCount(stage: 'New Convert', count: 3),
  ],
  contactedWithin24h: 80,
  followupCompletionRate: 75,
  neglectedConverts: 1,
  baptisedPct: 40,
  plantedPct: 20,
  newThisWeek: 2,
  newThisMonth: 7,
  tractsShared: 5,
);

/// The real router, wrapped so the test can drive it the way the app does.
class _Harness extends ConsumerStatefulWidget {
  const _Harness();

  /// The router the harness built, so a test can navigate the way the app does
  /// instead of only asserting the first frame.
  static WidgetRef? ref;

  @override
  ConsumerState<_Harness> createState() => _HarnessState();
}

class _HarnessState extends ConsumerState<_Harness> {
  @override
  Widget build(BuildContext context) {
    _Harness.ref = ref;
    return MaterialApp.router(routerConfig: ref.watch(appRouterProvider));
  }
}

Future<void> _pump(
  WidgetTester tester,
  SessionState session, {
  bool withDashboard = false,
  /// Phase 7.1: the tour is offered once per user. These tests are about the
  /// password gate, so the tour is marked seen — otherwise a signed-in session
  /// is redirected to /tour and the assertions below never see the shell.
  /// `tour_redirect_test.dart` covers the tour itself.
  bool tourSeen = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(() => _FixedSession(session)),
        localStoreProvider.overrideWithValue(MemoryLocalStore()),
        if (tourSeen)
          tourSeenProvider.overrideWith(() => _TourSeen(session.user?.id)),
        apiClientProvider.overrideWith(
          (Ref ref) =>
              ApiClient(baseUrl: 'http://fake', transport: FakeTransport.empty()),
        ),
        // Only the "signed-in lands on the dashboard" case renders a data
        // screen; the others never reach the shell.
        if (withDashboard) myDashboardProvider.overrideWith((Ref ref) async => _payload),
        if (withDashboard)
          unitChildrenProvider.overrideWith(
            (Ref ref, String? unitId) async => const <UnitTotal>[],
          ),
        if (withDashboard)
          unitDescendantsProvider.overrideWith(
            (Ref ref, String? unitId) async => const <UnitTotal>[],
          ),
      ],
      child: const _Harness(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a restricted account cannot stay on a data route', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _restricted());

    _Harness.ref!.read(appRouterProvider).go(GoYeRoutes.dashboardPath);
    await tester.pumpAndSettle();

    expect(find.byType(ChangePasswordScreen), findsOneWidget);
    // The shell — and with it the sidebar, the tabs and every data screen —
    // must not be under the form.
    expect(find.byType(AppShell), findsNothing);
    expect(find.byType(DashboardScreen), findsNothing);
  });

  testWidgets('the splash does not become a dead end for a restricted account', (
    WidgetTester tester,
  ) async {
    // Restoring lands on /splash first. If the splash were exempt, the user would
    // sit on the logo forever, which is exactly what a broken app looks like.
    await _pump(tester, _restricted());
    expect(find.byType(ChangePasswordScreen), findsOneWidget);
  });

  testWidgets('a signed-in user on the change screen is sent to the dashboard', (
    WidgetTester tester,
  ) async {
    // The reverse case: after a successful change the status flips, and this
    // route must stop being reachable — otherwise a stale link or a back button
    // puts a normal user on a password form again.
    await _pump(tester, _signedIn(), withDashboard: true);

    _Harness.ref!.read(appRouterProvider).go(GoYeRoutes.changePasswordPath);
    await tester.pumpAndSettle();

    expect(find.byType(ChangePasswordScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
    expect(find.text('Go-Ye Nigeria'), findsWidgets);
  });

  testWidgets('the change screen is a full-screen route, not a shell child', (
    WidgetTester tester,
  ) async {
    await _pump(tester, _restricted());
    // A bottom bar or sidebar would invite the user to navigate to data the API
    // will refuse; it is outside the ShellRoute on purpose.
    expect(find.byKey(AppShell.bottomBarKey), findsNothing);
    expect(find.byKey(AppShell.sideBarKey), findsNothing);
  });
}

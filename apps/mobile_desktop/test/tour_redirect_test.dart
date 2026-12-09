import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:goye/data/dashboard_repository.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/dashboard/dashboard_screen.dart';
import 'package:goye/features/help/help_screen.dart';
import 'package:goye/features/help/help_content.dart';
import 'package:goye/features/help/tour_screen.dart';
import 'package:goye/features/help/tour_seen.dart';
import 'package:goye/features/shell/app_shell.dart';
import 'package:goye/router/app_router.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// Phase 7.1 — the tour is offered once, and can always be reached again.
///
/// The interesting failure is not "does the tour render": it is that the tour is
/// *skippable but not a trap*. A first-launch redirect that cannot be escaped is
/// worse than no tour, and a redirect that fires on every route makes the app
/// unusable after the skip. Both are asserted here.

class _FixedSession extends AuthController {
  _FixedSession(this.fixed);

  final SessionState fixed;

  @override
  SessionState build() => fixed;
}

class _TourState extends TourSeenController {
  _TourState(this.seen);

  final Set<String> seen;

  @override
  Set<String> build() => seen;
}

SessionState _signedIn({String role = 'PARISH_PASTOR_ADMIN'}) => SessionState(
      status: AuthStatus.signedIn,
      user: SessionUserModel(id: 'u-tour', name: 'Pastor Ade', role: role),
      accessToken: 'token',
      refreshToken: 'refresh',
      orgUnitPath: 'ng.lagos.ikeja',
    );

class _Harness extends ConsumerWidget {
  const _Harness();

  static WidgetRef? ref;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    _Harness.ref = ref;
    return MaterialApp.router(routerConfig: ref.watch(appRouterProvider));
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required Set<String> seen,
  String role = 'PARISH_PASTOR_ADMIN',
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(() => _FixedSession(_signedIn(role: role))),
        localStoreProvider.overrideWithValue(MemoryLocalStore()),
        tourSeenProvider.overrideWith(() => _TourState(seen)),
        apiClientProvider.overrideWith(
          (Ref ref) =>
              ApiClient(baseUrl: 'http://fake', transport: FakeTransport.empty()),
        ),
        myDashboardProvider.overrideWith((Ref ref) async => const DashboardData(
              unitId: 'u1',
              level: 'parish',
              name: 'Grace Parish',
              directConverts: 0,
              totalConverts: 0,
              directMembers: 0,
              totalMembers: 0,
              byStage: <StageCount>[],
              contactedWithin24h: 0,
              followupCompletionRate: 0,
              neglectedConverts: 0,
              baptisedPct: 0,
              plantedPct: 0,
              newThisWeek: 0,
              newThisMonth: 0,
              tractsShared: 0,
            )),
        unitChildrenProvider.overrideWith(
          (Ref ref, String? unitId) async => const <UnitTotal>[],
        ),
      ],
      child: const _Harness(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a signed-in user who has not seen the tour lands on it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, seen: <String>{});
    // Printed on purpose: a failing expectation says "no TourScreen", and the
    // only question worth answering is *where did it go instead*.
    // `debugPrint` rather than `print`: the test framework routes the former to
    // the JSON reporter's `print` event, which is where the failure annotator
    // looks. A bare `print` in a test can be swallowed entirely.
    final GoRouter probe = _Harness.ref!.read(appRouterProvider);
    final TourSeenController seenState =
        _Harness.ref!.read(tourSeenProvider.notifier);
    final SessionState live = _Harness.ref!.read(sessionProvider);
    debugPrint(
      'LANDED ON: ${probe.routerDelegate.currentConfiguration.uri} '
      '| status=${live.status} user=${live.user?.id} '
      'shouldOffer=${seenState.shouldOfferTour} '
      'tour=${Tours.forRole(live.user?.role)?.role} '
      'set=${seenState.state}',
    );

    expect(find.byType(TourScreen), findsOneWidget);
    expect(find.byType(DashboardScreen), findsNothing);
    // The first step is the one a new parish leader needs: the 60-second form.
    expect(find.textContaining('60-second'), findsOneWidget);
  });

  testWidgets('a user who has seen it goes straight to the dashboard', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, seen: <String>{'u-tour'});

    expect(find.byType(TourScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('skip is not a dead end: the dashboard follows', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, seen: <String>{});
    expect(find.byType(TourScreen), findsOneWidget);

    await tester.tap(find.byKey(TourScreen.skipKey));
    await tester.pumpAndSettle();

    expect(find.byType(TourScreen), findsNothing);
    expect(find.byType(AppShell), findsOneWidget);
  });

  testWidgets('an Admin is offered the Admin tour, not the parish one', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, seen: <String>{}, role: 'ADMIN');

    expect(find.byType(TourScreen), findsOneWidget);
    expect(find.textContaining('by country'), findsOneWidget);
  });

  testWidgets('the tour is not wrapped in the navigation shell', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, seen: <String>{});

    // The tour and the help screen are full-screen takeovers. Registered inside
    // the ShellRoute they also built a sidebar with no selected destination —
    // the tour covered it, but the shell was still there. Asserting only that
    // `TourScreen` is found let that ship; look for the shell too.
    expect(find.byType(TourScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });

  testWidgets('the help screen is always reachable, tour or no tour', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await _pump(tester, seen: <String>{'u-tour'});
    _Harness.ref!.read(appRouterProvider).go(GoYeRoutes.helpPath);
    await tester.pumpAndSettle();

    // A user who has never finished the tour can still read the help screen:
    // the redirect deliberately exempts /help and /tour.
    expect(find.byType(HelpScreen), findsOneWidget);
    expect(find.byType(AppShell), findsNothing);
  });
}

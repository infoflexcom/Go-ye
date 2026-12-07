import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../common/language.dart';
import '../data/session.dart';
import '../features/auth/login_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/shell/app_shell.dart';
import '../theme/app_theme.dart';

/// Route names and paths in one place: navigation never uses a raw string at a
/// call site, so a rename is a compile error rather than a 404 screen.
abstract final class GoYeRoutes {
  static const String splash = 'splash';
  static const String splashPath = '/';

  static const String login = 'login';
  static const String loginPath = '/login';

  static const String dashboard = 'dashboard';
  static const String dashboardPath = '/dashboard';
}

/// One bottom-bar / sidebar entry.
@immutable
class GoYeDestination {
  const GoYeDestination({
    required this.path,
    required this.icon,
    required this.selectedIcon,
    required this.key,
  });

  final String path;
  final IconData icon;
  final IconData selectedIcon;

  /// Localisation key read through [Strings].
  final String key;

  String label(Strings strings) => strings.get(key);
}

/// Destinations available to this session.
///
/// Admin gets the global drill-down; a unit leader gets their level's view.
/// Modules that a role cannot use (Admin has no unit, so no "my unit" table)
/// are absent rather than disabled: a greyed-out button is a support call.
List<GoYeDestination> goYeDestinations(SessionState session) {
  return <GoYeDestination>[
    const GoYeDestination(
      path: GoYeRoutes.dashboardPath,
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard,
      key: 'dashboard',
    ),
  ];
}

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final GoRouter router = GoRouter(
    initialLocation: GoYeRoutes.splashPath,
    debugLogDiagnostics: false,
    refreshListenable: _SessionRefresh(ref),
    redirect: (BuildContext context, GoRouterState state) {
      final SessionState session = ref.read(sessionProvider);
      final String location = state.matchedLocation;
      final bool atSplash = location == GoYeRoutes.splashPath;
      final bool atLogin = location == GoYeRoutes.loginPath;

      switch (session.status) {
        case AuthStatus.restoring:
          // Stay on the splash: reading the saved token is fast, and flashing
          // the login screen first is what makes an app feel broken.
          return atSplash ? null : GoYeRoutes.splashPath;
        case AuthStatus.signedOut:
          return atLogin ? null : GoYeRoutes.loginPath;
        case AuthStatus.signedIn:
          if (atSplash || atLogin) return GoYeRoutes.dashboardPath;
          return null;
      }
    },
    routes: <RouteBase>[
      GoRoute(
        name: GoYeRoutes.splash,
        path: GoYeRoutes.splashPath,
        builder: (BuildContext context, GoRouterState state) =>
            const SplashScreen(),
      ),
      GoRoute(
        name: GoYeRoutes.login,
        path: GoYeRoutes.loginPath,
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: <RouteBase>[
          GoRoute(
            name: GoYeRoutes.dashboard,
            path: GoYeRoutes.dashboardPath,
            builder: (BuildContext context, GoRouterState state) =>
                const DashboardScreen(),
          ),
        ],
      ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) => Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.explore_off_outlined, size: 44, color: GoYeColors.red),
              const SizedBox(height: 12),
              Text(
                'That screen does not exist on this device.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go(GoYeRoutes.dashboardPath),
                child: const Text('Back to the dashboard'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Bridges Riverpod state to go_router's `refreshListenable`, so a sign-out
/// while on a protected route immediately lands on the login screen.
class _SessionRefresh extends ChangeNotifier {
  _SessionRefresh(Ref ref) {
    _subscription = ref.listen<SessionState>(
      sessionProvider,
      (SessionState? previous, SessionState next) {
        if (previous?.status != next.status) notifyListeners();
      },
    );
  }

  late final ProviderSubscription<SessionState> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

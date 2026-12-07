import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/splash/splash_screen.dart';

/// Route names live here so navigation never uses raw strings at call sites.
abstract final class GoYeRoutes {
  static const String splash = 'splash';
  static const String splashPath = '/';
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: GoYeRoutes.splashPath,
    debugLogDiagnostics: false,
    routes: [
      GoRoute(
        name: GoYeRoutes.splash,
        path: GoYeRoutes.splashPath,
        builder: (context, state) => const SplashScreen(),
      ),
    ],
  );
});

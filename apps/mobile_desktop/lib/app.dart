import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_strings.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root widget: one shell for Android, iOS and Windows.
class GoYeApp extends ConsumerWidget {
  const GoYeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: '${GoYeStrings.appName} — ${GoYeStrings.tagline}',
      debugShowCheckedModeBanner: false,
      theme: GoYeTheme.light(),
      routerConfig: router,
      builder: (context, child) {
        // Keep text scaling sane for field workers on small cheap phones.
        final scaler = MediaQuery.textScalerOf(context).clamp(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.6,
        );
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: scaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_strings.dart';
import 'common/language.dart';
import 'data/user_scoped_providers.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root widget: one shell for Android, iOS and Windows.
class GoYeApp extends ConsumerWidget {
  const GoYeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Clears the previous person's data when the signed-in user changes.
    ref.watch(userScopeWatcherProvider);
    final router = ref.watch(appRouterProvider);
    final GoYeLanguage language = ref.watch(languageProvider);
    return MaterialApp.router(
      title: '${GoYeStrings.appName} — ${GoYeStrings.tagline}',
      debugShowCheckedModeBanner: false,
      theme: GoYeTheme.light(),
      // The framework locale: English or French only, because Flutter ships
      // Material translations for those two. Everything the app itself draws —
      // including dates and numbers — comes from Strings in the chosen language.
      locale: Locale(language.materialLocaleTag),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Only the two the framework itself translates; see
      // GoYeLanguage.materialLocaleTag for why the other four are absent here.
      supportedLocales: const <Locale>[Locale('en'), Locale('fr')],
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

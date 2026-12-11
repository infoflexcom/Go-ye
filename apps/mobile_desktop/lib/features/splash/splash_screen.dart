import 'package:flutter/material.dart';

import '../../app_strings.dart';
import '../../theme/app_theme.dart';
import 'widgets/infoflex_footer.dart';

/// Phase 1 hello-world: the brand splash shown on every client.
/// App logo (logo.jpg family) centred, app name, and the
/// "Built by Infoflex" footer (Infoflex logo — never used as an app icon).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  static const Key logoKey = Key('splash-app-logo');
  static const Key titleKey = Key('splash-app-title');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GoYeColors.white,
      body: SafeArea(
        child: Column(
          children: [
            const Expanded(child: _BrandBlock()),
            const InfoflexFooter(),
          ],
        ),
      ),
    );
  }
}

class _BrandBlock extends StatelessWidget {
  const _BrandBlock();

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Logo scales with the window: phone, tablet, desktop.
        final double logoSize = (constraints.biggest.shortestSide * 0.42).clamp(96.0, 220.0);
        return Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/app_logo.png',
                  key: SplashScreen.logoKey,
                  width: logoSize,
                  height: logoSize,
                  filterQuality: FilterQuality.high,
                  semanticLabel: '${GoYeStrings.appName} logo',
                ),
                const SizedBox(height: 24),
                Text(
                  GoYeStrings.appName,
                  key: SplashScreen.titleKey,
                  style: text.displaySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  GoYeStrings.tagline,
                  style: text.titleLarge?.copyWith(color: GoYeColors.textMuted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  GoYeStrings.organisation,
                  style: text.labelMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 28),
                // The router moves on as soon as the saved session is read;
                // this spinner is what the user sees during that moment.
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(strokeWidth: 2.6),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

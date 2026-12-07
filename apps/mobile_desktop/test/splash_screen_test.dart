import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye/app.dart';
import 'package:goye/features/splash/splash_screen.dart';
import 'package:goye/features/splash/widgets/infoflex_footer.dart';
import 'package:goye/data/session.dart';

class _RestoringSession extends AuthController {
  @override
  SessionState build() => const SessionState.restoring();
}

void main() {
  // The splash is the router's first frame while the session is being restored.
  // Pin that state so the branding assertions do not depend on a token on disk.
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionProvider.overrideWith(() => _RestoringSession()),
        ],
        child: const GoYeApp(),
      ),
    );
    await tester.pump();
  }

  testWidgets('splash shows the app logo and title', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(SplashScreen.logoKey), findsOneWidget);
    expect(find.byKey(SplashScreen.titleKey), findsOneWidget);
    expect(find.text('Go-Ye'), findsOneWidget);
  });

  testWidgets('splash shows the Built by Infoflex footer', (tester) async {
    await pumpApp(tester);

    expect(find.byKey(InfoflexFooter.footerKey), findsOneWidget);
    expect(find.text('Built by Infoflex'), findsOneWidget);
  });

  testWidgets('app logo image resolves from bundled assets', (tester) async {
    await pumpApp(tester);

    final Image logo = tester.widget<Image>(find.byKey(SplashScreen.logoKey));
    expect((logo.image as AssetImage).assetName, 'assets/images/app_logo.png');
  });
}

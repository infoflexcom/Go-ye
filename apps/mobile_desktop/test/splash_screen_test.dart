import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye/app.dart';
import 'package:goye/features/splash/splash_screen.dart';
import 'package:goye/features/splash/widgets/infoflex_footer.dart';

void main() {
  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: GoYeApp()));
    await tester.pumpAndSettle();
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

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/notifications/notifications_repository.dart';
import 'package:goye/features/shell/app_shell.dart';

import 'support/fake_api.dart';

/// Slice 4 — the unread count is shown on More and on the notifications entry,
/// not only on the dashboard bell.
class _LanguageFixed extends LanguageController {
  _LanguageFixed(this.value);
  final GoYeLanguage value;

  @override
  GoYeLanguage build() => value;
}

Future<void> _pumpShell(
  WidgetTester tester, {
  required double width,
  required int unread,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionProvider.overrideWith(
          () => FixedSession(testSession(role: 'PARISH_PASTOR_ADMIN')),
        ),
        languageProvider.overrideWith(
          () => _LanguageFixed(GoYeLanguage.en),
        ),
        unreadCountProvider.overrideWithValue(unread),
      ],
      child: const MaterialApp(
        home: AppShell(location: '/dashboard', child: SizedBox()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the phone bar shows the unread count on More', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, width: 400, unread: 3);

    expect(
      find.descendant(
        of: find.byKey(AppShell.bottomBarKey),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('More shows the count on the notifications entry', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, width: 400, unread: 3);

    await tester.tap(find.byIcon(Icons.more_horiz));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, 'Notifications'),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('no badge is shown when nothing is unread', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, width: 400, unread: 0);

    expect(
      find.descendant(
        of: find.byKey(AppShell.bottomBarKey),
        matching: find.byType(Badge),
      ),
      findsNothing,
    );
  });

  testWidgets('the wide sidebar shows the count on the notifications entry', (
    WidgetTester tester,
  ) async {
    await _pumpShell(tester, width: 1400, unread: 5);

    expect(
      find.descendant(
        of: find.byKey(AppShell.sideBarKey),
        matching: find.text('5'),
      ),
      findsOneWidget,
    );
  });
}

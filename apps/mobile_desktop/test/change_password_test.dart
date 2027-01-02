import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/data/session.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/features/auth/change_password_screen.dart';
import 'package:goye_api/goye_api.dart';

import 'support/expect_text.dart';
import 'support/fake_api.dart';

/// Phase 6.2 — the screen an account sees exactly once.
///
/// The interesting cases are the refusals, not the happy path. A password screen
/// that accepts a password shorter than the rule, or the very password it was
/// given, removes the only benefit of creating the account this way.
void main() {
  const Strings en = Strings(GoYeLanguage.en);

  Widget app(FakeTransport transport) => fakeApp(
    transport: transport,
    session: SessionState(
      status: AuthStatus.mustChangePassword,
      user: const SessionUserModel(
        id: 'u-1',
        name: 'First Administrator',
        role: 'ADMIN',
      ),
      accessToken: 'restricted-token',
      refreshToken: 'refresh-token',
    ),
    child: const MaterialApp(home: ChangePasswordScreen()),
  );

  /// Canned answers for the two endpoints the screen can reach.
  FakeTransport transportWith({int status = 200, String? code}) =>
      FakeTransport(<String, Object? Function(ApiRequest)>{
        'POST /auth/password/change': (ApiRequest _) {
          if (status >= 400) {
            throw ApiException(statusCode: status, message: 'refused', code: code);
          }
          return <String, Object?>{
            'accessToken': 'full-token',
            'refreshToken': 'full-refresh',
            'expiresIn': 900,
            'mustChangePassword': false,
            'user': <String, Object?>{
              'id': 'u-1',
              'name': 'First Administrator',
              'role': 'ADMIN',
            },
          };
        },
        'GET /users/me': (ApiRequest _) => <String, Object?>{
          'id': 'u-1',
          'role': 'ADMIN',
          'orgUnitId': null,
          'orgUnitPath': null,
        },
      });

  Future<void> fill(
    WidgetTester tester, {
    required String current,
    required String next,
    String? confirm,
  }) async {
    await tester.enterText(
      find.byKey(ChangePasswordScreen.currentFieldKey),
      current,
    );
    await tester.enterText(find.byKey(ChangePasswordScreen.newFieldKey), next);
    await tester.enterText(
      find.byKey(ChangePasswordScreen.confirmFieldKey),
      confirm ?? next,
    );
  }

  testWidgets('explains why it appeared and shows three fields', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(app(transportWith()));
    await tester.pumpAndSettle();

    expectText(en.get('chooseYourPassword'));
    expectText(en.get('chooseYourPasswordWhy'));
    expect(find.byKey(ChangePasswordScreen.currentFieldKey), findsOneWidget);
    expect(find.byKey(ChangePasswordScreen.newFieldKey), findsOneWidget);
    expect(find.byKey(ChangePasswordScreen.confirmFieldKey), findsOneWidget);
  });

  testWidgets('refuses fewer than 12 characters without a round trip', (
    WidgetTester tester,
  ) async {
    final FakeTransport transport = transportWith();
    await tester.pumpWidget(app(transport));
    await tester.pumpAndSettle();

    await fill(tester, current: 'issued-password', next: 'eleven-char');
    await tester.tap(find.byKey(ChangePasswordScreen.submitKey));
    await tester.pumpAndSettle();

    expectText(en.get('passwordTooShort'));
    expect(transport.requests, isEmpty, reason: 'pure client-side rule');
  });

  testWidgets('refuses two different entries', (WidgetTester tester) async {
    final FakeTransport transport = transportWith();
    await tester.pumpWidget(app(transport));
    await tester.pumpAndSettle();

    await fill(
      tester,
      current: 'issued-password',
      next: 'a-long-new-password',
      confirm: 'a-long-new-passwerd',
    );
    await tester.tap(find.byKey(ChangePasswordScreen.submitKey));
    await tester.pumpAndSettle();

    expectText(en.get('passwordsDoNotMatch'));
    expect(transport.requests, isEmpty);
  });

  testWidgets('refuses the password it was given', (WidgetTester tester) async {
    final FakeTransport transport = transportWith();
    await tester.pumpWidget(app(transport));
    await tester.pumpAndSettle();

    const String issued = 'the-issued-password';
    await fill(tester, current: issued, next: issued);
    await tester.tap(find.byKey(ChangePasswordScreen.submitKey));
    await tester.pumpAndSettle();

    expectText(en.get('passwordUnchanged'));
    expect(transport.requests, isEmpty);
  });

  testWidgets('posts both passwords in the shape the API expects', (
    WidgetTester tester,
  ) async {
    final FakeTransport transport = transportWith();
    await tester.pumpWidget(app(transport));
    await tester.pumpAndSettle();

    await fill(
      tester,
      current: 'issued-password',
      next: 'green-palm-branch-2026',
    );
    await tester.tap(find.byKey(ChangePasswordScreen.submitKey));
    await tester.pumpAndSettle();

    final ApiRequest change = transport.requests.firstWhere(
      (ApiRequest r) => r.url == '/auth/password/change',
    );
    expect(change.method, 'POST');
    expect(change.body, <String, Object?>{
      'currentPassword': 'issued-password',
      'newPassword': 'green-palm-branch-2026',
    });
  });

  testWidgets('a refused change keeps what was typed', (
    WidgetTester tester,
  ) async {
    // Wrong current password: the form must survive so the correction is one
    // field. A form that clears itself makes the user retype a 20-character
    // password they cannot see.
    final FakeTransport transport = transportWith(status: 401, code: 'invalid_credentials');
    await tester.pumpWidget(app(transport));
    await tester.pumpAndSettle();

    await fill(
      tester,
      current: 'not-the-issued-one',
      next: 'green-palm-branch-2026',
    );
    await tester.tap(find.byKey(ChangePasswordScreen.submitKey));
    await tester.pumpAndSettle();

    expect(find.byKey(ChangePasswordScreen.errorKey), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(ChangePasswordScreen.newFieldKey))
          .controller
          ?.text,
      'green-palm-branch-2026',
    );
  });

  testWidgets('offers sign-out, so the wrong account is not a dead end', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(app(transportWith()));
    await tester.pumpAndSettle();
    expect(find.byKey(ChangePasswordScreen.signOutKey), findsOneWidget);
  });

  testWidgets('renders at 320 dp and 2x text without overflowing', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(app(transportWith()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(ChangePasswordScreen.submitKey), findsOneWidget);
  });

  group('the session', () {
    testWidgets('treats a /users/me 403 as "a password is owed" on restore', (
      WidgetTester tester,
    ) async {
      // The refresh response carries tokens only, so the flag has to come from
      // the first authenticated call. This is the path a returning user takes,
      // and the one most likely to regress silently: without it a restored
      // account lands in a shell where every screen 403s.
      final FakeTransport transport = FakeTransport(
        <String, Object? Function(ApiRequest)>{
          'POST /auth/refresh': (ApiRequest _) => <String, Object?>{
            'accessToken': 'new-access',
            'refreshToken': 'new-refresh',
            'expiresIn': 900,
          },
          'GET /users/me': (ApiRequest _) => throw ApiException(
            statusCode: 403,
            message: 'choose a new password',
            code: 'password_change_required',
          ),
        },
      );
      // Seeded before the app starts, the way a previous run would have left it.
      final MemoryLocalStore store = MemoryLocalStore();
      await store.write('session_refresh_token', 'saved-refresh');

      late WidgetRef ref;
      await tester.pumpWidget(
        fakeApp(
          transport: transport,
          session: const SessionState.restoring(),
          store: store,
          child: MaterialApp(
            home: Consumer(
              builder: (BuildContext context, WidgetRef r, Widget? _) {
                ref = r;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      await ref.read(sessionProvider.notifier).restore();
      await tester.pumpAndSettle();

      final SessionState restored = ref.read(sessionProvider);
      expect(
        restored.status,
        AuthStatus.mustChangePassword,
        reason: 'a restored session that owes a password must not reach the shell',
      );
      expect(restored.needsPasswordChange, isTrue);
      // The token is real, so the screen it lands on can actually submit.
      expect(restored.accessToken, 'new-access');
    });
  });
}

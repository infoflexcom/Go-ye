import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/features/admin/messages_screen.dart';
import 'package:goye/router/app_router.dart';
import 'package:goye_api/goye_api.dart';

import 'support/expect_text.dart';
import 'support/fake_api.dart';

/// 4.1 — the Admin message-usage screen.
///
/// The screen exists to answer "are we inside the month's budget?" and to make
/// an unconfigured channel visible. Both are asserted here, plus the null
/// `remaining` an unlimited channel returns (the shape that used to crash the
/// generated model).
Map<String, Object?> usageJson({
  double smsUsed = 137,
  double? smsRemaining = 1863,
  double smsCap = 2000,
  bool smsAllows = true,
  bool emailConfigured = false,
}) => <String, Object?>{
  'month': '2026-12',
  'generatedAt': '2026-12-07T10:00:00.000Z',
  'channels': <Map<String, Object?>>[
    <String, Object?>{
      'kind': 'sms',
      'provider': 'termii',
      'configured': true,
      'monthlyCap': smsCap,
      'sentThisMonth': smsUsed,
      'remaining': smsRemaining,
      'allowsMessages': smsAllows,
    },
    <String, Object?>{
      'kind': 'email',
      'provider': 'mock',
      'configured': emailConfigured,
      'monthlyCap': 5000,
      'sentThisMonth': 0,
      'remaining': null,
      'allowsMessages': false,
    },
  ],
  'byKind': <Map<String, Object?>>[
    <String, Object?>{
      'channel': 'sms',
      'kind': 'otp',
      'month': '2026-12',
      'used': smsUsed,
      'rejected': 2,
    },
  ],
  'totals': <String, Object?>{
    'used': smsUsed,
    'cap': smsCap + 5000,
    'rejected': 2,
  },
};

void main() {
  testWidgets('shows this month\'s spend, the cap and the refused count', (
    tester,
  ) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        'GET /notifications/usage': (ApiRequest _) => usageJson(),
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: 'ADMIN', unitId: null),
        child: const MaterialApp(home: MessagesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expectText('Month 2026-12');
    // Totals are summed across channels; the per-channel rows below use each
    // channel's own cap, which is not the same number.
    expectText('137 of 7000 messages sent');
    expect(find.textContaining('2 message(s) refused'), findsOneWidget);
    // Per channel: used / cap, and the refusals per message kind.
    expect(find.text('137 / 2000'), findsOneWidget);
    expect(find.text('0 sent'), findsOneWidget); // email: remaining is null
    expect(find.text('sms · otp'), findsOneWidget);
    expect(find.text('137 sent · 2 refused'), findsOneWidget);
  });

  testWidgets('names the channels that have no vendor configured', (
    tester,
  ) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        'GET /notifications/usage': (ApiRequest _) => usageJson(),
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: 'ADMIN', unitId: null),
        child: const MaterialApp(home: MessagesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // "0 sent" and "cannot send" are different facts; the banner says which.
    expectKey(MessagesScreen.unconfiguredKey);
    expect(find.textContaining('Not configured: email'), findsOneWidget);
  });

  testWidgets('a channel at its cap says so instead of looking healthy', (
    tester,
  ) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        'GET /notifications/usage': (ApiRequest _) => usageJson(
          smsUsed: 2000,
          smsRemaining: 0,
          smsAllows: false,
        ),
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: 'ADMIN', unitId: null),
        child: const MaterialApp(home: MessagesScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Both cards are empty: sms is at its cap and email allows nothing. Each
    // says why — findsOneWidget would mean the reason is attached to the wrong
    // card or missing from one of them.
    expect(
      find.text('No messages will be sent until the cap resets next month.'),
      findsNWidgets(2),
    );
  });

  testWidgets('the admin-only destination is offered to Admin and not to a parish', (
    tester,
  ) async {
    final List<GoYeDestination> admin = goYeDestinations(
      testSession(role: 'ADMIN', unitId: null),
    );
    expect(admin.map((GoYeDestination d) => d.key), contains('messages'));

    final List<GoYeDestination> parish = goYeDestinations(
      testSession(role: 'PARISH_PASTOR_ADMIN'),
    );
    expect(parish.map((GoYeDestination d) => d.key), isNot(contains('messages')));
  });
}

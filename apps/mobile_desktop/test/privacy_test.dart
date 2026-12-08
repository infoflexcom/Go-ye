import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/features/privacy/privacy_sheet.dart';
import 'package:goye_api/goye_api.dart';

import 'support/expect_text.dart';
import 'support/fake_api.dart';

/// 4.3 — the per-record privacy sheet.
///
/// The three promises a data subject can check from the app: see the consent they
/// gave, export everything, and remove everything in one confirmed tap.
Map<String, Object?> consentJson({
  bool granted = true,
  List<Map<String, Object?>> history = const <Map<String, Object?>>[],
}) => <String, Object?>{
  'entity': 'converts',
  'entityId': 'c1',
  'granted': granted,
  'timestamp': '2026-12-01T09:00:00.000Z',
  'textVersion': '2026-12-v1',
  'text': 'I agree that Go-Ye may store my details…',
  'history': history,
};

Map<String, Object?> exportJson() => <String, Object?>{
  'entity': 'converts',
  'exportedAt': '2026-12-07T10:00:00.000Z',
  'textVersion': '2026-12-v1',
  'person': <String, Object?>{
    'id': 'c1',
    'full_name': 'Ada Obi',
    'phone': '+2348011111111',
  },
  'consent': <Map<String, Object?>>[],
  'stageHistory': <Map<String, Object?>>[],
  'followupTasks': <Map<String, Object?>>[],
  'followupLogs': <Map<String, Object?>>[],
  'memberRecord': null,
  'erasureRequests': <Map<String, Object?>>[],
};

Future<FakeTransport> pumpPrivacy(
  WidgetTester tester, {
  Map<String, Object?>? consent,
  bool eraseFails = false,
}) async {
  final FakeTransport transport = FakeTransport(
    <String, Object? Function(ApiRequest)>{
      'GET /privacy/consent-text': (ApiRequest _) => <String, Object?>{
        'version': '2026-12-v1',
        'text':
            'I agree that Go-Ye (RCCG Evangelism Directorate) may store my name, '
            'phone number and address to follow me up…',
      },
      'GET /privacy/converts/c1/consent': (ApiRequest _) =>
          consent ?? consentJson(),
      'GET /privacy/converts/c1/export': (ApiRequest _) => exportJson(),
      'POST /privacy/converts/c1/consent': (ApiRequest _) => <String, Object?>{
        'ok': true,
        'action': 'withdrawn',
        'textVersion': '2026-12-v1',
      },
      'POST /privacy/converts/c1/erase': (ApiRequest _) {
        if (eraseFails) {
          throw ApiException(statusCode: 400, message: 'Already removed.');
        }
        return <String, Object?>{
          'ok': true,
          'requestId': 'e1',
          'method': 'anonymised',
          'clearedFields': <String>[
            'full_name',
            'phone',
            'address',
            'notes',
            'gender',
            'age_range',
          ],
        };
      },
    },
  );

  await tester.pumpWidget(
    fakeApp(
      transport: transport,
      session: testSession(),
      // The sheet is a modal in the real app; a Scaffold needs a MaterialApp
      // ancestor for Directionality, which this test supplies itself.
      child: const MaterialApp(
        home: Scaffold(
          body: PrivacySheet(entity: 'converts', id: 'c1', name: 'Ada Obi'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return transport;
}

void main() {
  testWidgets('shows that consent was given, with its version and the wording', (
    tester,
  ) async {
    await pumpPrivacy(tester);

    expect(find.text('Privacy — Ada Obi'), findsOneWidget);
    expect(find.text('Consent given'), findsOneWidget);
    expect(find.text('text 2026-12-v1'), findsOneWidget);

    await tester.tap(find.byKey(PrivacySheet.consentKey));
    await tester.pumpAndSettle();
    expect(find.textContaining('RCCG Evangelism Directorate'), findsOneWidget);
  });

  testWidgets('a withdrawn consent says so, and shows the history', (
    tester,
  ) async {
    await pumpPrivacy(
      tester,
      consent: consentJson(
        granted: false,
        history: <Map<String, Object?>>[
          <String, Object?>{
            'id': 'h1',
            'action': 'withdrawn',
            'text_version': '2026-12-v1',
            'actor_user_id': null,
            'created_at': '2026-12-06T10:00:00.000Z',
            'note': 'Asked us to stop calling',
          },
        ],
      ),
    );

    // The sheet is one long column; if the whole body is missing the failure
    // above says so, and this line says which branch it took.
    expect(
      find.textContaining('Consent withdrawn'),
      findsWidgets,
      reason: 'the withdrawn state did not render',
    );
    expect(find.textContaining('withdrawn'), findsWidgets);
    expect(find.textContaining('Asked us to stop calling'), findsOneWidget);
  });

  testWidgets('export shows the person\'s whole record in a dialog', (tester) async {
    await pumpPrivacy(tester);

    await tester.tap(find.byKey(PrivacySheet.exportKey));
    await tester.pumpAndSettle();

    expect(find.text('Everything held about Ada Obi'), findsOneWidget);
    // The document includes the identifying data being exported.
    expect(find.textContaining('Ada Obi'), findsWidgets);
    expect(find.textContaining('+2348011111111'), findsWidgets);
  });

  testWidgets('erasure is confirmed by name, then reports what was cleared', (
    tester,
  ) async {
    final FakeTransport transport = await pumpPrivacy(tester);

    await tester.tap(find.byKey(PrivacySheet.eraseKey));
    await tester.pumpAndSettle();

    // The confirmation names the person and says it cannot be undone.
    expect(find.text('Remove my data?'), findsOneWidget);
    expect(find.textContaining('Ada Obi'), findsWidgets);
    expect(find.textContaining('cannot be undone'), findsOneWidget);

    await tester.tap(find.text('Remove the data'));
    await tester.pumpAndSettle();

    expect(transport.requestsTo('POST', '/privacy/converts/c1/erase'), hasLength(1));
    expect(find.text('Data removed. 6 field(s) cleared.'), findsOneWidget);
  });

  testWidgets('cancelling the erasure dialog makes no request', (tester) async {
    final FakeTransport transport = await pumpPrivacy(tester);

    await tester.tap(find.byKey(PrivacySheet.eraseKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(transport.requestsTo('POST', '/privacy/converts/c1/erase'), isEmpty);
  });

  testWidgets('withdrawing consent confirms first and records the event', (
    tester,
  ) async {
    final FakeTransport transport = await pumpPrivacy(tester);

    await tester.tap(find.byKey(PrivacySheet.withdrawKey));
    await tester.pumpAndSettle();
    expect(find.text('Withdraw consent?'), findsOneWidget);
    expect(find.textContaining('will stop being contacted'), findsOneWidget);

    await tester.tap(find.byKey(PrivacySheet.confirmKey));
    await tester.pumpAndSettle();

    final List<ApiRequest> posts = transport.requestsTo(
      'POST',
      '/privacy/converts/c1/consent',
    );
    expect(posts, hasLength(1));
    expect((posts.single.body! as Map<String, Object?>)['action'], 'withdrawn');
    expect(find.textContaining('Consent withdrawn'), findsOneWidget);
  });

  testWidgets('an erasure the server refuses is shown, not swallowed', (
    tester,
  ) async {
    await pumpPrivacy(tester, eraseFails: true);

    await tester.tap(find.byKey(PrivacySheet.eraseKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove the data'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Already removed.'), findsOneWidget);
  });
}

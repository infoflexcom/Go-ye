import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/features/feedback/feedback_inbox_screen.dart';
import 'package:goye/features/feedback/feedback_repository.dart';
import 'package:goye/features/feedback/feedback_screen.dart';
import 'package:goye/router/app_router.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// 8.3 — the feedback screens.
///
/// The failures worth asserting are the ones a person would meet: a message
/// filed under the wrong category, a vote count shown as "7.0", an inbox that
/// says a message is unanswered when the API says it was answered, and a send
/// that fails silently so the user thinks it went.
///
/// Nothing here re-derives the API's rules; those are pinned in
/// `apps/api/src/feedback/feedback.spec.ts` and, for the constraints, by running
/// the migration against a real PostgreSQL.
void main() {
  // ------------------------------------------------------------- fixtures

  Map<String, Object?> feedbackJson({
    String id = 'f1',
    String status = 'new',
    String body = 'The follow-up list shows a blank name.',
    String? adminNote,
    String category = 'bug',
    String? appVersion = '0.5.0',
  }) => <String, Object?>{
    'id': id,
    'user_id': 'user-1',
    'user_name': 'Ada Obi',
    'user_role': 'PARISH_PASTOR_ADMIN',
    'org_unit_id': 'unit-parish',
    'category': category,
    'body': body,
    'screen': '/followup',
    'app_version': appVersion,
    'status': status,
    'admin_note': adminNote,
    'handled_by': null,
    'handled_at': null,
    'created_at': '2026-12-01T09:30:00.000Z',
    'updated_at': '2026-12-01T09:30:00.000Z',
  };

  Map<String, Object?> featureJson({
    String id = 'i1',
    String title = 'Offline mode for the soul-winner form',
    String status = 'proposed',
    String? shippedIn,
    double votes = 7,
    bool voted = false,
  }) => <String, Object?>{
    'id': id,
    'user_id': 'user-1',
    'user_name': 'Ada Obi',
    'user_role': 'PARISH_PASTOR_ADMIN',
    'title': title,
    'detail': 'Our area has no network on Sundays.',
    'status': status,
    'shipped_in': shippedIn,
    'admin_note': null,
    'votes': votes,
    'voted': voted,
    'created_at': '2026-12-01T09:30:00.000Z',
    'updated_at': '2026-12-01T09:30:00.000Z',
  };

  Map<String, Object?> inboxJson({
    List<Map<String, Object?>>? items,
    double total = 4,
    double newCount = 1,
    double inProgress = 1,
    double answered = 1,
    double closed = 1,
  }) => <String, Object?>{
    'items': items ?? <Map<String, Object?>>[feedbackJson()],
    'total': total,
    'counts': <String, Object?>{
      'newCount': newCount,
      'inProgress': inProgress,
      'answered': answered,
      'closed': closed,
    },
  };

  // ------------------------------------------------------------- helpers

  Future<FakeTransport> pumpFeedback(
    WidgetTester tester, {
    Map<String, Object? Function(ApiRequest)> extra =
        const <String, Object? Function(ApiRequest)>{},
    String role = 'PARISH_PASTOR_ADMIN',
    List<Map<String, Object?>>? mine,
  }) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        'GET /feedback/mine': (ApiRequest _) =>
            mine ?? <Map<String, Object?>>[feedbackJson()],
        ...extra,
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: role),
        child: const MaterialApp(home: FeedbackScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return transport;
  }

  Future<FakeTransport> pumpInbox(
    WidgetTester tester, {
    Map<String, Object? Function(ApiRequest)> extra =
        const <String, Object? Function(ApiRequest)>{},
  }) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        'GET /feedback/inbox': (ApiRequest _) => inboxJson(),
        ...extra,
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: 'ADMIN'),
        child: const MaterialApp(home: FeedbackInboxScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return transport;
  }

  Future<FakeTransport> pumpIdeas(
    WidgetTester tester, {
    Map<String, Object? Function(ApiRequest)> extra =
        const <String, Object? Function(ApiRequest)>{},
    List<Map<String, Object?>>? ideas,
  }) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        'GET /feature-requests': (ApiRequest _) =>
            ideas ?? <Map<String, Object?>>[featureJson()],
        ...extra,
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: 'PARISH_PASTOR_ADMIN'),
        child: const MaterialApp(home: FeatureRequestsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return transport;
  }

  // ------------------------------------------------------- navigation

  group('navigation', () {
    test('every role is offered feedback and the idea log', () {
      // A feedback button only some roles can see is not a feedback button.
      List<String> keys(String role) => goYeDestinations(testSession(role: role))
          .map((GoYeDestination d) => d.key)
          .toList();

      for (final String role in <String>[
        'ADMIN',
        'COUNTRY_LEADER',
        'PARISH_PASTOR_ADMIN',
        'SOUL_WINNER',
      ]) {
        expect(keys(role), contains('feedback'), reason: role);
        expect(keys(role), contains('featureRequests'), reason: role);
      }
    });

    test('the inbox is Admin only', () {
      // It shows everything everyone sent, so it follows the same rule as the
      // other Admin consoles.
      List<String> keys(String role) => goYeDestinations(testSession(role: role))
          .map((GoYeDestination d) => d.key)
          .toList();

      // The key is `messageInbox`, not `feedbackInbox`. This assertion used to
      // name `feedbackInbox` — which is not in the catalogue — so it passed while
      // the Admin sidebar rendered the raw key. `check_i18n` now reads destination
      // keys, and this test names the key that actually exists.
      expect(keys('ADMIN'), contains('messageInbox'));
      expect(keys('PARISH_PASTOR_ADMIN'), isNot(contains('messageInbox')));
      expect(keys('COUNTRY_LEADER'), isNot(contains('messageInbox')));
    });

    test('feedback does not take a bottom-bar slot from the daily work', () {
      // Six labelled items do not fit a 360 dp phone (A-23); feedback is
      // occasional, so it belongs behind "More", not beside the converts list.
      final List<GoYeDestination> all = goYeDestinations(
        testSession(role: 'PARISH_PASTOR_ADMIN'),
      );
      final GoYeDestination feedback = all.firstWhere(
        (GoYeDestination d) => d.key == 'feedback',
      );
      expect(feedback.primary, isFalse);
    });
  });

  // ---------------------------------------------------- sending feedback

  group('sending feedback', () {
    testWidgets('posts the chosen category and the typed words', (
      WidgetTester tester,
    ) async {
      final FakeTransport transport = await pumpFeedback(
        tester,
        extra: <String, Object? Function(ApiRequest)>{
          'POST /feedback': (ApiRequest _) => feedbackJson(),
        },
      );

      await tester.tap(find.byKey(FeedbackScreen.categoryKey));
      await tester.pumpAndSettle();
      // Pick a category that is not the default, so a screen that always sends
      // 'bug' fails here instead of passing by coincidence.
      await tester.tap(find.text('I have a question').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(FeedbackScreen.bodyFieldKey),
        'How do I move a convert to another parish?',
      );
      await tester.tap(find.byKey(FeedbackScreen.sendKey));
      await tester.pumpAndSettle();

      final List<ApiRequest> posts = transport.requestsTo('POST', '/feedback');
      expect(posts, hasLength(1));
      final Map<String, dynamic> sent =
          posts.single.body as Map<String, dynamic>;
      expect(sent['category'], 'question');
      expect(sent['body'], 'How do I move a convert to another parish?');
      // The version travels with the message so a defect can be tied to a build.
      expect(sent['appVersion'], isNotNull);
    });

    testWidgets('refuses an empty message without calling the server', (
      WidgetTester tester,
    ) async {
      // A button that spins and then fails on an empty box wastes the user's
      // one gesture.
      final FakeTransport transport = await pumpFeedback(tester);

      await tester.tap(find.byKey(FeedbackScreen.sendKey));
      await tester.pumpAndSettle();

      expect(transport.requestsTo('POST', '/feedback'), isEmpty);
      expect(find.text('Nothing to send yet.'), findsOneWidget);
    });

    testWidgets('reports a failed send instead of pretending it went', (
      WidgetTester tester,
    ) async {
      // The one failure that looks like success.
      final FakeTransport transport = await pumpFeedback(tester);
      transport.failStatus = 0; // offline

      await tester.enterText(find.byKey(FeedbackScreen.bodyFieldKey), 'Help');
      await tester.tap(find.byKey(FeedbackScreen.sendKey));
      await tester.pumpAndSettle();

      // The field still holds the words, so they are not lost.
      final TextField field = tester.widget<TextField>(
        find.byKey(FeedbackScreen.bodyFieldKey),
      );
      expect(field.controller!.text, 'Help');
      expect(find.byKey(FeedbackScreen.sentBannerKey), findsNothing);
    });

    testWidgets('clears the box and confirms after a successful send', (
      WidgetTester tester,
    ) async {
      await pumpFeedback(
        tester,
        extra: <String, Object? Function(ApiRequest)>{
          'POST /feedback': (ApiRequest _) => feedbackJson(),
        },
      );

      await tester.enterText(
        find.byKey(FeedbackScreen.bodyFieldKey),
        'A real message',
      );
      await tester.tap(find.byKey(FeedbackScreen.sendKey));
      await tester.pumpAndSettle();

      final TextField field = tester.widget<TextField>(
        find.byKey(FeedbackScreen.bodyFieldKey),
      );
      expect(field.controller!.text, isEmpty);
      expect(find.byKey(FeedbackScreen.sentBannerKey), findsOneWidget);
    });

    testWidgets('shows the office reply on your own message', (
      WidgetTester tester,
    ) async {
      // The reason a person can see their history at all: to find out what
      // happened to what they reported.
      await pumpFeedback(
        tester,
        mine: <Map<String, Object?>>[
          feedbackJson(
            status: 'answered',
            adminNote: 'Fixed in the next release.',
          ),
        ],
      );

      expect(
        find.textContaining('Fixed in the next release.'),
        findsOneWidget,
      );
      expect(find.textContaining('Answered'), findsOneWidget);
    });

    testWidgets('says so when there is nothing yet', (
      WidgetTester tester,
    ) async {
      await pumpFeedback(tester, mine: <Map<String, Object?>>[]);
      expect(find.text('No messages yet.'), findsOneWidget);
    });
  });

  // ------------------------------------------------------------- inbox

  group('the Admin inbox', () {
    testWidgets('shows every count from one response', (
      WidgetTester tester,
    ) async {
      // The counts and the list come from the same call, so they cannot
      // disagree — but a screen that reads the wrong field shows "1" forever.
      await pumpInbox(tester);

      expect(find.textContaining('Feedback inbox 4'), findsOneWidget);
      expect(find.textContaining('New 1'), findsOneWidget);
      expect(find.textContaining('Being looked at 1'), findsOneWidget);
      expect(find.textContaining('Answered 1'), findsOneWidget);
      expect(find.textContaining('Closed 1'), findsOneWidget);
    });

    testWidgets('filters by state through the API, not by hiding rows', (
      WidgetTester tester,
    ) async {
      // A client-side filter over one page would show a partial inbox and call
      // it "the new ones".
      final FakeTransport transport = await pumpInbox(
        tester,
        extra: <String, Object? Function(ApiRequest)>{
          'GET /feedback/inbox': (ApiRequest _) => inboxJson(),
        },
      );

      await tester.tap(find.textContaining('New 1').first);
      await tester.pumpAndSettle();

      final List<ApiRequest> calls = transport.requestsTo(
        'GET',
        '/feedback/inbox',
      );
      expect(
        // `query` is nullable on ApiRequest, so this is not `r.query['status']`.
        calls.any((ApiRequest r) => r.query?['status'] == 'new'),
        isTrue,
        reason: 'the filter must reach the server',
      );
    });

    testWidgets('saves a reply and marks the message answered', (
      WidgetTester tester,
    ) async {
      final FakeTransport transport = await pumpInbox(
        tester,
        extra: <String, Object? Function(ApiRequest)>{
          'PATCH /feedback/f1': (ApiRequest _) =>
              feedbackJson(status: 'answered', adminNote: 'Sorted'),
        },
      );

      // The reply box is inside the expansion tile.
      await tester.tap(find.textContaining('blank name').first);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(FeedbackInboxScreen.replyFieldKey),
        'Sorted',
      );
      await tester.ensureVisible(find.byKey(FeedbackInboxScreen.saveReplyKey));
      await tester.tap(find.byKey(FeedbackInboxScreen.saveReplyKey));
      await tester.pumpAndSettle();

      final List<ApiRequest> patches = transport.requestsTo(
        'PATCH',
        '/feedback/f1',
      );
      expect(patches, hasLength(1));
      final Map<String, dynamic> sent =
          patches.single.body as Map<String, dynamic>;
      expect(sent['status'], 'answered');
      expect(sent['adminNote'], 'Sorted');
    });

    testWidgets('a failed inbox is an error, not an empty inbox', (
      WidgetTester tester,
    ) async {
      // An empty list and a failed request must not look the same: "no one has
      // written to us" is a different fact from "we could not ask".
      final FakeTransport transport = FakeTransport(
        <String, Object? Function(ApiRequest)>{
          'GET /feedback/inbox': (ApiRequest _) => inboxJson(),
        },
      )..failStatus = 0;

      await tester.pumpWidget(
        fakeApp(
          transport: transport,
          session: testSession(role: 'ADMIN'),
          child: const MaterialApp(home: FeedbackInboxScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No messages yet.'), findsNothing);
      expect(find.byKey(FeedbackInboxScreen.countsKey), findsNothing);
    });
  });

  // ------------------------------------------------------- feature log

  group('the feature-request log', () {
    testWidgets('rounds the vote count instead of printing a decimal', (
      WidgetTester tester,
    ) async {
      // Every JSON number is a double in this client, and a log that reads
      // "7.0" is the same defect class as 8.1's "31.0 tracts".
      await pumpIdeas(tester);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('7.0'), findsNothing);
    });

    testWidgets('votes for an idea and takes it back with the same button', (
      WidgetTester tester,
    ) async {
      final FakeTransport transport = await pumpIdeas(
        tester,
        extra: <String, Object? Function(ApiRequest)>{
          'POST /feature-requests/i1/vote': (ApiRequest _) =>
              featureJson(votes: 8, voted: true),
        },
      );

      await tester.tap(find.byIcon(Icons.thumb_up_outlined));
      await tester.pumpAndSettle();

      expect(transport.requestsTo('POST', '/feature-requests/i1/vote'), hasLength(1));
    });

    testWidgets('withdraws an existing vote with a DELETE', (
      WidgetTester tester,
    ) async {
      // The direction has to follow the server's state, not the local guess —
      // otherwise a double tap could add twice.
      final FakeTransport transport = await pumpIdeas(
        tester,
        ideas: <Map<String, Object?>>[featureJson(votes: 8, voted: true)],
        extra: <String, Object? Function(ApiRequest)>{
          'DELETE /feature-requests/i1/vote': (ApiRequest _) =>
              featureJson(votes: 7, voted: false),
        },
      );

      await tester.tap(find.byIcon(Icons.thumb_up));
      await tester.pumpAndSettle();

      expect(
        transport.requestsTo('DELETE', '/feature-requests/i1/vote'),
        hasLength(1),
      );
    });

    testWidgets('a shipped idea says which release it arrives in', (
      WidgetTester tester,
    ) async {
      // The only question a user has about their own idea (D-64).
      await pumpIdeas(
        tester,
        ideas: <Map<String, Object?>>[
          featureJson(status: 'shipped', shippedIn: '0.9.0'),
        ],
      );

      expect(
        find.textContaining('Arriving in version 0.9.0'),
        findsOneWidget,
      );
    });

    testWidgets('refuses a title too short to mean anything', (
      WidgetTester tester,
    ) async {
      final FakeTransport transport = await pumpIdeas(tester);

      await tester.tap(find.byKey(FeatureRequestsScreen.proposeKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(FeatureRequestsScreen.titleFieldKey), 'a');
      await tester.tap(find.byKey(FeatureRequestsScreen.submitKey));
      await tester.pumpAndSettle();

      // No request: the same 3-character rule the API enforces, applied before
      // the round trip.
      expect(transport.requestsTo('POST', '/feature-requests'), isEmpty);
    });

    testWidgets('says so when there are no ideas', (WidgetTester tester) async {
      await pumpIdeas(tester, ideas: <Map<String, Object?>>[]);
      expect(find.text('No ideas yet. Be the first.'), findsOneWidget);
    });
  });

  // ------------------------------------------------------------ mapping

  group('FeedbackState', () {
    test('maps the API strings and refuses an unknown one', () {
      // An unknown state must not silently read as "New" — see stateLabel.
      expect(FeedbackState.fromWire('new'), FeedbackState.fresh);
      expect(FeedbackState.fromWire('in_progress'), FeedbackState.inProgress);
      expect(FeedbackState.fromWire('answered'), FeedbackState.answered);
      expect(FeedbackState.fromWire('closed'), FeedbackState.closed);
      expect(FeedbackState.fromWire('ignored'), isNull);
      expect(FeedbackState.fromWire(null), isNull);
    });

    test('every state has a wire value the API accepts', () {
      // The enum and the database CHECK must not drift.
      expect(
        FeedbackState.values.map((FeedbackState s) => s.wire).toList(),
        <String>['new', 'in_progress', 'answered', 'closed'],
      );
    });

    test('every category has the wire value the API accepts', () {
      expect(
        FeedbackCategory.values.map((FeedbackCategory c) => c.wire).toList(),
        <String>['bug', 'question', 'praise', 'complaint', 'other'],
      );
    });
  });

  group('formatDate', () {
    test('formats the API date and never throws on a bad one', () {
      expect(formatDate('2026-12-01T09:30:00.000Z'), matches(r'^\d{4}-\d{2}-\d{2}$'));
      // A malformed date is shown as it arrived rather than crashing a list.
      expect(formatDate('not a date'), 'not a date');
      expect(formatDate(null), '');
    });
  });
}

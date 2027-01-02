import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:goye/common/language.dart';
import 'package:goye/features/followup/followup_repository.dart';
import 'package:goye/features/followup/followup_screen.dart';
import 'package:goye/features/tracts/tracts_repository.dart';
import 'package:goye/features/tracts/tracts_screen.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// Every clipboard write the share tests make.
late MemoryClipboardWriter clipboard;

Map<String, Object?> taskJson({
  String id = 't1',
  String kind = 'call',
  bool overdue = false,
  String status = 'pending',
  int escalationLevel = 0,
}) => <String, Object?>{
  // The tasks endpoint selects SQL columns, so the keys are snake_case.
  'id': id,
  'convert_id': 'c1',
  'convert_name': 'Ada Obi',
  'convert_phone': '+2348011111111',
  'assigned_user_id': 'user-1',
  'assigned_user_name': 'Test Worker',
  'kind': kind,
  'due_at': '2026-12-07T09:00:00.000Z',
  'status': status,
  'outcome': null,
  'completed_at': null,
  'escalation_level': escalationLevel,
  'escalated_to_user_id': null,
  'org_unit_id': 'unit-parish',
  'overdue': overdue,
};

Map<String, Object?> tractJson({
  String id = 'tr1',
  bool published = true,
  String language = 'EN',
  String kind = 'text',
}) => <String, Object?>{
  'id': id,
  'title': 'Who is Jesus?',
  'language': language,
  'kind': kind,
  'body': 'God loves you and sent his Son.',
  'media_url': null,
  'thumbnail_url': null,
  'is_published': published,
  'created_at': '2026-11-01T10:00:00.000Z',
  'updated_at': '2026-11-01T10:00:00.000Z',
};

void main() {
  // The share flow writes to the clipboard, and the test binding has no
  // platform channel for it: `Clipboard.setData` never answers there, which
  // hung the flow before it could confirm anything.
  setUp(() {
    clipboard = MemoryClipboardWriter();
  });

  group('3.5 follow-up', () {
    Future<FakeTransport> pumpFollowup(
      WidgetTester tester, {
      List<Map<String, Object?>> tasks = const <Map<String, Object?>>[],
      Map<String, Object? Function(ApiRequest)> extra =
          const <String, Object? Function(ApiRequest)>{},
    }) async {
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        'GET /followup/tasks': (ApiRequest _) => tasks,
        'GET /followup/summary': (ApiRequest _) => <String, Object?>{
          'dueToday': tasks.length,
          'overdue': 0,
          'doneThisWeek': 4,
          'completionRate': 80,
        },
        ...extra,
      });
      await tester.pumpWidget(
        fakeApp(
          transport: transport,
          session: testSession(role: 'FOLLOWUP_WORKER'),
          child: const MaterialApp(home: FollowupScreen()),
        ),
      );
      await tester.pumpAndSettle();
      return transport;
    }

    testWidgets('Today lists the Day 1 call with its convert', (tester) async {
      await pumpFollowup(tester, tasks: <Map<String, Object?>>[taskJson()]);

      expect(find.byKey(FollowupScreen.listKey), findsOneWidget);
      expect(find.text('Ada Obi'), findsOneWidget);
      expect(find.textContaining('Day 1'), findsOneWidget);
    });

    testWidgets('an empty Today list says why it is good news', (tester) async {
      await pumpFollowup(tester);

      expect(find.byKey(FollowupScreen.todayTabKey), findsOneWidget);
      expect(find.text('Nothing due right now'), findsOneWidget);
    });

    testWidgets('the overdue tab asks the API for overdue tasks', (
      tester,
    ) async {
      final FakeTransport transport = await pumpFollowup(
        tester,
        tasks: <Map<String, Object?>>[taskJson(overdue: true)],
      );

      // 'Overdue' labels both the summary pill and the scope segment.
      await tester.tap(
        find.descendant(
          of: find.byType(SegmentedButton<TaskScope>),
          matching: find.text('Overdue'),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        transport.requestsTo('GET', '/followup/tasks').last.query?['scope'],
        'overdue',
      );
      expect(find.textContaining('late'), findsOneWidget);
    });

    testWidgets('completing a task requires an outcome note', (tester) async {
      final FakeTransport transport = await pumpFollowup(
        tester,
        tasks: <Map<String, Object?>>[taskJson()],
      );

      await tester.tap(find.widgetWithText(TextButton, 'Done'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark done'));
      await tester.pumpAndSettle();

      // Nothing was sent: an empty note is refused in the UI as well as by the API.
      expect(transport.requestsTo('POST', '/followup/tasks/t1/complete'), isEmpty);
      expect(find.text('An outcome note is required.'), findsOneWidget);
    });

    testWidgets('a note is what gets posted when the task is done', (
      tester,
    ) async {
      final FakeTransport transport = await pumpFollowup(
        tester,
        tasks: <Map<String, Object?>>[taskJson()],
        extra: <String, Object? Function(ApiRequest)>{
          'POST /followup/tasks/t1/complete': (ApiRequest _) =>
              taskJson(status: 'done'),
        },
      );

      await tester.tap(find.widgetWithText(TextButton, 'Done'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'Prayed with her; coming Sunday',
      );
      await tester.tap(find.text('Mark done'));
      await tester.pumpAndSettle();

      final ApiRequest post = transport
          .requestsTo('POST', '/followup/tasks/t1/complete')
          .single;
      expect(
        (post.body! as Map<String, Object?>)['outcome'],
        'Prayed with her; coming Sunday',
      );
    });

    test('the ladder labels match the API task kinds', () {
      // Reminder wording is translated now (Phase 4.5), so the kind alone is not
      // enough: the same ladder has to read in each language.
      expect(taskKindLabel('call', GoYeLanguage.en), contains('Day 1'));
      expect(taskKindLabel('pray', GoYeLanguage.en), contains('Day 3'));
      expect(taskKindLabel('visit', GoYeLanguage.en), contains('Day 7'));
      expect(taskKindLabel('check_in', GoYeLanguage.en), contains('Week 2'));
    });

    test('the ladder is translated, not just relabelled', () {
      final String english = taskKindLabel('call', GoYeLanguage.en);
      for (final GoYeLanguage language in GoYeLanguage.values) {
        final String text = taskKindLabel('call', language);
        expect(text, isNotEmpty);
        if (language != GoYeLanguage.en) {
          expect(text, isNot(english), reason: '${language.label} is English');
        }
      }
    });
  });

  group('3.6 tracts', () {
    Future<FakeTransport> pumpTracts(
      WidgetTester tester, {
      List<Map<String, Object?>> tracts = const <Map<String, Object?>>[],
      Map<String, Object? Function(ApiRequest)> extra =
          const <String, Object? Function(ApiRequest)>{},
      String role = 'PARISH_PASTOR_ADMIN',
    }) async {
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        if (role == 'ADMIN') 'GET /tracts/admin': (ApiRequest _) => tracts,
        'GET /tracts': (ApiRequest _) => tracts,
        'GET /tracts/analytics': (ApiRequest _) => <String, Object?>{
          'shares': 12,
          'opens': 9,
          'openRate': 75,
          'byChannel': <Object?>[
            <String, Object?>{'channel': 'whatsapp', 'shares': 10, 'opens': 8},
            <String, Object?>{'channel': 'sms', 'shares': 2, 'opens': 1},
          ],
          'byTract': <Object?>[
            <String, Object?>{'tract_id': 'tr1', 'title': 'Who is Jesus?', 'shares': 12, 'opens': 9},
          ],
        },
        ...extra,
      });
      await tester.pumpWidget(
        fakeApp(
          transport: transport,
          session: testSession(role: role),
          child: const MaterialApp(home: TractsScreen()),
          clipboard: clipboard,
        ),
      );
      await tester.pumpAndSettle();
      return transport;
    }

    testWidgets('the library lists published tracts only', (tester) async {
      await pumpTracts(tester, tracts: <Map<String, Object?>>[tractJson()]);

      expect(find.byKey(TractsScreen.listKey), findsOneWidget);
      expect(find.text('Who is Jesus?'), findsOneWidget);
      expect(find.textContaining('text · EN'), findsOneWidget);
    });

    testWidgets('a language chip filters the library', (tester) async {
      final FakeTransport transport = await pumpTracts(
        tester,
        tracts: <Map<String, Object?>>[tractJson()],
      );

      await tester.tap(find.widgetWithText(ChoiceChip, 'Yorùbá'));
      await tester.pumpAndSettle();

      expect(
        transport.requestsTo('GET', '/tracts').last.query?['language'],
        'Yoruba',
      );
    });

    testWidgets('sharing asks for a trackable link and copies the message', (
      tester,
    ) async {
      final FakeTransport transport = await pumpTracts(
        tester,
        tracts: <Map<String, Object?>>[tractJson()],
        extra: <String, Object? Function(ApiRequest)>{
          'POST /tracts/tr1/share': (ApiRequest _) => <String, Object?>{
            'id': 's1',
            'tract_id': 'tr1',
            'tract_title': 'Who is Jesus?',
            'channel': 'whatsapp',
            'trackable_link': 'https://goye.test/t/abc123',
            'share_token': 'abc123',
            'opens': 0,
            'org_unit_id': 'unit-parish',
            'created_at': '2026-12-07T10:00:00.000Z',
            // Phase 4.1: the API pre-renders the message and the deep link, so
            // the app copies the server's text verbatim.
            'share_link':
                'https://wa.me/?text=Server%20message%20https%3A%2F%2Fgoye.test%2Ft%2Fabc123',
            'share_text':
                'Server message\n\nWho is Jesus? \u2014 https://goye.test/t/abc123',
          },
        },
      );

      // The card sits below the fold on the test surface; build it by scrolling
      // to it rather than tapping whatever happens to be painted.
      await tester.scrollUntilVisible(
        find.widgetWithText(FilledButton, 'Share').first,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Share').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Share to WhatsApp'));
      await tester.pumpAndSettle();

      final ApiRequest post =
          transport.requestsTo('POST', '/tracts/tr1/share').single;
      expect((post.body! as Map<String, Object?>)['channel'], 'whatsapp');
      expect(find.textContaining('Ready to paste into WhatsApp'), findsOneWidget);
      // The message the user is about to paste carries the trackable link, not
      // the plain library URL: that link is what the analytics count.
      expect(clipboard.last, contains('https://goye.test/t/abc123'));
      // And it is the server's rendering, not the app's own fallback.
      expect(clipboard.last, startsWith('Server message'));
    });

    testWidgets('Admin sees drafts and a publish action', (tester) async {
      await pumpTracts(
        tester,
        role: 'ADMIN',
        tracts: <Map<String, Object?>>[tractJson(published: false)],
      );

      expect(find.text('draft'), findsOneWidget);
      expect(find.byKey(TractsScreen.newTractKey), findsOneWidget);
      expect(find.text('Publish'), findsOneWidget);
    });

    testWidgets('analytics shows shares, opens and the open rate', (
      tester,
    ) async {
      await pumpTracts(tester, tracts: <Map<String, Object?>>[tractJson()]);

      await tester.tap(find.byKey(TractsScreen.analyticsKey));
      await tester.pumpAndSettle();

      expect(find.text('12'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('75%'), findsOneWidget);
      expect(find.text('whatsapp'), findsOneWidget);
    });
  });
}

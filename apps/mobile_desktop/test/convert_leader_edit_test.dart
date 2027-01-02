import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/common/rejected_writes_banner.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/converts/convert_detail_screen.dart';
import 'package:goye/features/converts/convert_permissions.dart';
import 'package:goye/features/converts/converts_repository.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// Slice 3 — the leader edit and reassign controls on the convert detail screen.
///
/// Role visibility is decided by [ConvertPermissions], so it is tested both as a
/// pure rule and through the real screen. The API and RLS enforce the same rules;
/// these tests check what the person is shown, not what the server allows.
ConvertRow _row({String? assignee}) => ConvertRow.fromModel(
  ConvertModel.fromJson(<String, Object?>{
    ...convertJson(),
    'assigned_followup_user_id': assignee,
  }),
);

/// Routes the detail screen needs to open without a server.
Map<String, Object? Function(ApiRequest)> _detailRoutes() =>
    <String, Object? Function(ApiRequest)>{
      'GET /converts/c1': (ApiRequest _) => convertJson(),
      'GET /converts/c1/history': (ApiRequest _) => <Object?>[],
    };

Future<void> _pump(
  WidgetTester tester, {
  required SessionState session,
  required FakeTransport transport,
  MemoryLocalStore? store,
}) async {
  await tester.pumpWidget(
    fakeApp(
      transport: transport,
      session: session,
      store: store,
      child: MaterialApp(
        home: ConvertDetailScreen(convert: ConvertRow.fromModel(
          ConvertModel.fromJson(convertJson()),
        )),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('role visibility (rule)', () {
    test('a leader may edit and reassign', () {
      final ConvertPermissions p = ConvertPermissions.of(
        testSession(role: 'PARISH_PASTOR_ADMIN'),
        _row(),
      );
      expect(p.canEditAll, isTrue);
      expect(p.canReassign, isTrue);
    });

    test('Admin may edit and reassign any decision', () {
      final ConvertPermissions p = ConvertPermissions.of(
        testSession(role: 'ADMIN', unitId: null, path: null),
        _row(),
      );
      expect(p.canEditAll, isTrue);
      expect(p.canReassign, isTrue);
    });

    test('a follow-up worker may change only stage and notes, never reassign', () {
      final ConvertPermissions p = ConvertPermissions.of(
        testSession(role: 'FOLLOWUP_WORKER', unitId: 'unit-other'),
        _row(assignee: 'user-1'),
      );
      expect(p.canEditAll, isFalse);
      expect(p.canEditStageAndNotes, isTrue);
      expect(p.canReassign, isFalse);
    });

    test('a soul-winner outside the decision owner unit gets nothing', () {
      final ConvertPermissions p = ConvertPermissions.of(
        testSession(role: 'SOUL_WINNER', unitId: 'unit-elsewhere'),
        _row(),
      );
      expect(p.canEditAll, isFalse);
      expect(p.canReassign, isFalse);
    });
  });

  group('convert detail screen', () {
    testWidgets('a leader sees Edit and Reassign', (WidgetTester tester) async {
      await _pump(
        tester,
        session: testSession(role: 'PARISH_PASTOR_ADMIN'),
        transport: FakeTransport(_detailRoutes()),
      );
      expect(find.byKey(ConvertDetailScreen.editKey), findsOneWidget);
      expect(find.byKey(ConvertDetailScreen.reassignKey), findsOneWidget);
    });

    testWidgets('a follow-up worker sees Edit but not Reassign', (
      WidgetTester tester,
    ) async {
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        ..._detailRoutes(),
        'GET /converts/c1': (ApiRequest _) =>
            convertJson()..['assigned_followup_user_id'] = 'user-1',
      });
      await _pump(
        tester,
        session: testSession(role: 'FOLLOWUP_WORKER', unitId: 'unit-other'),
        transport: transport,
      );
      expect(find.byKey(ConvertDetailScreen.editKey), findsOneWidget);
      expect(find.byKey(ConvertDetailScreen.reassignKey), findsNothing);
    });

    testWidgets('a soul-winner outside the owner unit sees neither control', (
      WidgetTester tester,
    ) async {
      await _pump(
        tester,
        session: testSession(role: 'SOUL_WINNER', unitId: 'unit-elsewhere'),
        transport: FakeTransport(_detailRoutes()),
      );
      expect(find.byKey(ConvertDetailScreen.editKey), findsNothing);
      expect(find.byKey(ConvertDetailScreen.reassignKey), findsNothing);
    });

    testWidgets('an offline stage move is kept on the phone, not lost', (
      WidgetTester tester,
    ) async {
      // A taller window than the default 800x600: the decision screen is long,
      // and the stage control needs to be on screen to be tapped.
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      final FakeTransport transport = FakeTransport(_detailRoutes())
        ..failStatus = 0; // no network
      await _pump(
        tester,
        session: testSession(role: 'PARISH_PASTOR_ADMIN'),
        transport: transport,
      );

      // The stage control is below the fold on a phone-sized test screen.
      await tester.ensureVisible(find.text('Move here').first);
      await tester.tap(find.text('Move here').first);
      await tester.pumpAndSettle();

      expect(find.byKey(ConvertDetailScreen.noticeKey), findsOneWidget);
      expect(
        find.text(Strings(GoYeLanguage.en).get('savedOnPhone')),
        findsOneWidget,
      );
    });

    testWidgets('a refused offline change shows the refusal on the decision', (
      WidgetTester tester,
    ) async {
      final MemoryLocalStore store = MemoryLocalStore();
      await store.open();
      await store.write('sync_rejections', <Object?>[
        <String, Object?>{
          'entity': 'converts',
          'path': '/converts/c1',
          'clientUuid': 'rejected-1',
          'statusCode': 403,
          'message': 'Forbidden',
          'at': '2026-12-07T10:00:00.000Z',
        },
      ]);
      await _pump(
        tester,
        session: testSession(role: 'PARISH_PASTOR_ADMIN'),
        transport: FakeTransport(_detailRoutes()),
        store: store,
      );

      expect(find.byKey(RejectedWritesBanner.bannerKey), findsOneWidget);
      expect(
        find.text(Strings(GoYeLanguage.en).get('refusedOutOfScope')),
        findsOneWidget,
      );
    });
  });
}

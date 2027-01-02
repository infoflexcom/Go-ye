import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/common/rejected_writes_banner.dart';
import 'package:goye/features/converts/convert_detail_screen.dart';
import 'package:goye/features/converts/convert_reassign_sheet.dart';
import 'package:goye/features/converts/converts_repository.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// Slice 4 — the Reassign sheet driven end to end, as an Area leader.
///
/// The picker offers what the server returns for this leader: parishes and
/// follow-up workers in their subtree. These tests supply that list and check
/// the person's path through it: choose, confirm, and see the result.
String _en(String key) => Strings(GoYeLanguage.en).get(key);

Map<String, Object?> _unit(String id, String name, {String level = 'parish'}) =>
    <String, Object?>{
      'id': id,
      'parent_id': 'unit-area',
      'level': level,
      'name': name,
      'code': null,
      'path': 'ng.lag.ikeja.zone1.area1.$id',
      'address': null,
      'lat': null,
      'lng': null,
      'leader_name': null,
      'leader_phone': null,
      'leader_user_id': null,
      'is_active': true,
    };

/// The server accepts the change and returns the decision as it now reads.
Object? _savedPatch(ApiRequest _) => convertJson();

Map<String, Object? Function(ApiRequest)> _routes({
  Object? Function(ApiRequest)? patch,
}) => <String, Object? Function(ApiRequest)>{
  'GET /converts/c1': (ApiRequest _) => convertJson(),
  'GET /converts/c1/history': (ApiRequest _) => <Object?>[],
  'GET /org-units': (ApiRequest _) => <Object?>[
    _unit('parish-1', 'Grace Parish'),
    _unit('parish-2', 'Mercy Parish'),
    _unit('zone-1', 'Ikeja Zone', level: 'zone'),
  ],
  'GET /followup/assignees': (ApiRequest _) => <Object?>[
    <String, Object?>{
      'id': 'user-fu',
      'name': 'Ngozi Follow',
      'role': 'FOLLOWUP_WORKER',
      'unit_name': 'Mercy Parish',
    },
  ],
  'PATCH /converts/c1': patch ?? _savedPatch,
};

Future<void> _openDecision(WidgetTester tester, FakeTransport transport) async {
  // A taller window: the decision screen is long and the sheet sits over it.
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(
    fakeApp(
      transport: transport,
      session: testSession(
        role: 'AREA_LEADER',
        unitId: 'unit-area',
        path: 'ng.lag.ikeja.zone1.area1',
      ),
      child: MaterialApp(
        home: ConvertDetailScreen(
          convert: ConvertRow.fromModel(ConvertModel.fromJson(convertJson())),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Chooses Mercy Parish and Ngozi Follow, then presses Continue.
Future<void> _chooseAndContinue(WidgetTester tester) async {
  await tester.tap(find.byKey(ConvertDetailScreen.reassignKey));
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(ConvertReassignSheet.parishKey));
  await tester.pumpAndSettle();
  // The zone is not a parish, so it is not offered.
  expect(find.text('Ikeja Zone'), findsNothing);
  await tester.tap(find.text('Mercy Parish').last);
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(ConvertReassignSheet.workerKey));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Ngozi Follow · Mercy Parish').last);
  await tester.pumpAndSettle();

  await tester.tap(find.byKey(ConvertReassignSheet.continueKey));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'an Area leader reassigns, confirms, and sees the success message',
    (WidgetTester tester) async {
      final FakeTransport transport = FakeTransport(_routes());
      await _openDecision(tester, transport);

      await _chooseAndContinue(tester);
      // The confirmation comes before anything is sent.
      expect(find.text(_en('reassignConfirmTitle')), findsOneWidget);
      expect(transport.requestsTo('PATCH', '/converts/c1'), isEmpty);

      await tester.tap(find.byKey(ConvertReassignSheet.confirmKey));
      await tester.pumpAndSettle();

      final Object? body =
          transport.requestsTo('PATCH', '/converts/c1').single.body;
      expect((body! as Map<String, Object?>)['assignedParishId'], 'parish-2');
      expect(
        (body as Map<String, Object?>)['assignedFollowupUserId'],
        'user-fu',
      );
      expect(find.byKey(ConvertDetailScreen.noticeKey), findsOneWidget);
      expect(find.text(_en('reassignedDone')), findsOneWidget);
    },
  );

  testWidgets(
    'a server refusal (403) on the reassignment is shown, not reported as done',
    (WidgetTester tester) async {
      final FakeTransport transport = FakeTransport(
        _routes(
          patch: (ApiRequest _) =>
              throw ApiException(statusCode: 403, message: 'Forbidden'),
        ),
      );
      await _openDecision(tester, transport);

      await _chooseAndContinue(tester);
      await tester.tap(find.byKey(ConvertReassignSheet.confirmKey));
      await tester.pumpAndSettle();

      expect(transport.requestsTo('PATCH', '/converts/c1'), hasLength(1));
      expect(find.byKey(RejectedWritesBanner.bannerKey), findsOneWidget);
      // The refusal appears under the banner and in the banner itself.
      expect(find.text(_en('refusedOutOfScope')), findsWidgets);
      expect(find.text(_en('reassignedDone')), findsNothing);
      expect(find.byKey(ConvertDetailScreen.noticeKey), findsNothing);
    },
  );
}

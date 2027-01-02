import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/converts/convert_detail_screen.dart';
import 'package:goye/features/converts/convert_form_sheet.dart';
import 'package:goye/features/converts/converts_repository.dart';
import 'package:goye/features/converts/converts_screen.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// 3.2 — the convert flow through the real widgets.
///
/// Two things matter and both are tested here: the list renders what the API
/// says (including the stage pipeline), and a decision registered with no
/// network at all is still held on the device.
void main() {
  Future<FakeTransport> pumpList(
    WidgetTester tester, {
    List<Map<String, Object?>> rows = const <Map<String, Object?>>[],
    SessionState? session,
  }) async {
    final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
      'GET /converts': (ApiRequest _) => convertPage(rows),
      'GET /org-units': (ApiRequest _) => <Object?>[],
    });
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: session ?? testSession(),
        child: const MaterialApp(home: ConvertsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return transport;
  }

  testWidgets('the list shows a convert with its stage', (tester) async {
    await pumpList(tester, rows: <Map<String, Object?>>[convertJson()]);

    expect(find.byKey(ConvertsScreen.listKey), findsOneWidget);
    expect(find.text('Ada Obi'), findsOneWidget);
    expect(find.text('New Convert'), findsWidgets);
    expect(find.textContaining('+2348011111111'), findsOneWidget);
  });

  testWidgets('an empty register explains what to do next', (tester) async {
    await pumpList(tester);

    expect(find.text('No converts yet'), findsOneWidget);
    expect(find.byKey(ConvertsScreen.addButtonKey), findsOneWidget);
  });

  testWidgets('search asks the API with the text the user typed', (
    tester,
  ) async {
    final FakeTransport transport = await pumpList(
      tester,
      rows: <Map<String, Object?>>[convertJson()],
    );

    await tester.enterText(find.byKey(ConvertsScreen.searchFieldKey), 'Ada');
    await tester.pumpAndSettle();

    final ApiRequest request = transport
        .requestsTo('GET', '/converts')
        .last;
    expect(request.query?['search'], 'Ada');
  });

  testWidgets('a stage filter narrows the list to that stage', (tester) async {
    final FakeTransport transport = await pumpList(
      tester,
      rows: <Map<String, Object?>>[
        convertJson(),
        convertJson(id: 'c2', name: 'Bola Ade', stage: 'Baptised'),
      ],
    );

    // The chip strip scrolls horizontally, so scroll it into view first: the
    // later stages sit off-screen on a phone-width test surface.
    await tester.scrollUntilVisible(
      find.widgetWithText(ChoiceChip, 'Baptised'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Baptised'));
    await tester.pumpAndSettle();

    expect(
      transport.requestsTo('GET', '/converts').last.query?['stage'],
      'Baptised',
    );
  });

  testWidgets('the form refuses a decision without consent', (tester) async {
    await pumpList(tester);

    await tester.tap(find.byKey(ConvertsScreen.addButtonKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ConvertFormSheet.nameFieldKey), 'Child One');
    await tester.tap(find.byKey(ConvertFormSheet.saveKey));
    await tester.pumpAndSettle();

    expect(find.byKey(ConvertFormSheet.errorKey), findsOneWidget);
    expect(find.textContaining('Consent is required'), findsOneWidget);
  });

  testWidgets('a decision saved offline is kept on the device and queued', (
    tester,
  ) async {
    final MemoryStoreSpy store = MemoryStoreSpy();
    final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
      'GET /converts': (ApiRequest _) => convertPage(<Map<String, Object?>>[]),
      'GET /org-units': (ApiRequest _) => <Object?>[],
    });
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(),
        store: store,
        child: const MaterialApp(home: ConvertsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ConvertsScreen.addButtonKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ConvertFormSheet.nameFieldKey), 'Offline Ada');
    await tester.tap(find.byKey(ConvertFormSheet.consentKey));
    await tester.pumpAndSettle();

    // No network from here on: the write must still be kept.
    transport.failStatus = 0;
    await tester.tap(find.byKey(ConvertFormSheet.saveKey));
    await tester.pumpAndSettle();

    // The sheet closed and the cached row is visible with a "to sync" badge.
    expect(find.text('Offline Ada'), findsOneWidget);
    expect(find.text('to sync'), findsOneWidget);
    expect(store.rows.keys, contains('converts_cache'));

    // "I will follow up this decision" defaults on, and the queued payload
    // carries the recorder's own id so the server schedules the Day 1/3/7
    // ladder to them explicitly (testSession's id is 'user-1').
    final List<dynamic> queued =
        jsonDecode(store.rows['sync_queue']!) as List<dynamic>;
    final Map<String, dynamic> payload =
        (queued.single as Map)['payload'] as Map<String, dynamic>;
    expect(payload['assignedFollowupUserId'], 'user-1');
  });

  testWidgets('the detail screen advances the stage through the API', (
    tester,
  ) async {
    final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
      'GET /converts/c1': (ApiRequest _) => convertJson(),
      'PATCH /converts/c1': (ApiRequest _) =>
          convertJson(stage: "Believers' Class"),
      'GET /converts/c1/history': (ApiRequest _) => <Object?>[],
    });
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(),
        child: MaterialApp(
          home: ConvertDetailScreen(
            convert: ConvertRow.fromModel(
              ConvertModel.fromJson(convertJson()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Move here').first);
    await tester.pumpAndSettle();

    final ApiRequest patch = transport.requestsTo('PATCH', '/converts/c1').single;
    expect((patch.body! as Map<String, Object?>)['stage'], "Believers' Class");
  });
}

/// The in-memory store, exposed so a test can assert what was persisted.
class MemoryStoreSpy extends MemoryLocalStore {
  Map<String, String> get rows => debugRows;
}

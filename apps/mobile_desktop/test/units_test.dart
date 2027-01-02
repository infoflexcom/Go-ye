import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/dashboard/drilldown_screen.dart';
import 'package:goye/features/units/unit_edit_sheet.dart';
import 'package:goye/features/units/unit_form_sheet.dart';
import 'package:goye/features/units/units_screen.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// 3.1 — hierarchy management through the real tree.
void main() {
  Map<String, Object?> unitJson({
    required String id,
    required String name,
    required String level,
    String? parentId,
    String? path,
    String? leaderUserId,
  }) => <String, Object?>{
    'id': id,
    'parentId': parentId,
    'level': level,
    'name': name,
    'code': null,
    'path': path ?? name.toLowerCase(),
    'address': null,
    'lat': null,
    'lng': null,
    'leaderName': null,
    'leaderPhone': null,
    'leaderUserId': leaderUserId,
    'isActive': true,
  };

  Future<FakeTransport> pumpUnits(
    WidgetTester tester, {
    required List<Map<String, Object?>> units,
    Map<String, Object? Function(ApiRequest)> extra =
        const <String, Object? Function(ApiRequest)>{},
  }) async {
    final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
      'GET /org-units': (ApiRequest _) => units,
      'GET /users': (ApiRequest _) => <Object?>[],
      ...extra,
    });
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: 'ADMIN', unitId: null, path: null),
        child: const MaterialApp(home: UnitsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return transport;
  }

  testWidgets('Admin sees every country as a root', (tester) async {
    await pumpUnits(
      tester,
      units: <Map<String, Object?>>[
        unitJson(id: 'ng', name: 'Nigeria', level: 'country', path: 'ng'),
        unitJson(id: 'gh', name: 'Ghana', level: 'country', path: 'gh'),
      ],
    );

    expect(find.text('Nigeria'), findsOneWidget);
    expect(find.text('Ghana'), findsOneWidget);
    expect(find.textContaining('country'), findsWidgets);
  });

  testWidgets('the tree nests children under their parent', (tester) async {
    await pumpUnits(
      tester,
      units: <Map<String, Object?>>[
        unitJson(id: 'ng', name: 'Nigeria', level: 'country', path: 'ng'),
        unitJson(
          id: 'lag',
          name: 'Lagos',
          level: 'region',
          parentId: 'ng',
          path: 'ng.lag',
        ),
      ],
    );

    expect(find.text('Nigeria'), findsOneWidget);
    expect(find.text('Lagos'), findsOneWidget);
    // A country with a region beneath it says so.
    expect(find.textContaining('1 below'), findsOneWidget);
  });

  testWidgets('a unit with no leader is flagged, not hidden', (tester) async {
    await pumpUnits(
      tester,
      units: <Map<String, Object?>>[
        unitJson(id: 'ng', name: 'Nigeria', level: 'country', path: 'ng'),
      ],
    );

    expect(find.text('no leader'), findsOneWidget);
  });

  testWidgets('creating a country posts the level the role may create', (
    tester,
  ) async {
    final FakeTransport transport = await pumpUnits(
      tester,
      units: <Map<String, Object?>>[],
      extra: <String, Object? Function(ApiRequest)>{
        'POST /org-units': (ApiRequest _) =>
            unitJson(id: 'ng', name: 'Nigeria', level: 'country', path: 'ng'),
      },
    );

    // The empty state offers the one useful action.
    await tester.tap(find.text('Create a country'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(UnitFormSheet.nameFieldKey), 'Nigeria');
    await tester.tap(find.byKey(UnitFormSheet.saveKey));
    await tester.pumpAndSettle();

    final ApiRequest post = transport.requestsTo('POST', '/org-units').single;
    final Map<String, dynamic> body = post.body! as Map<String, dynamic>;
    expect(body['name'], 'Nigeria');
    expect(body['level'], 'country');
    expect(body['parentId'], isNull);
  });

  testWidgets('a parish pastor is not offered a child level', (tester) async {
    final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
      'GET /org-units': (ApiRequest _) => <Object?>[
        unitJson(
          id: 'p1',
          name: 'Grace Parish',
          level: 'parish',
          path: 'ng.lag.p1',
          leaderUserId: 'user-1',
        ),
      ],
    });
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: 'PARISH_PASTOR_ADMIN'),
        child: const MaterialApp(home: UnitsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(UnitsScreen.addButtonKey), findsNothing);
    expect(find.byIcon(Icons.add_circle_outline), findsNothing);
  });

  test('child level rules come from the hierarchy, not the UI', () {
    expect(SessionState.childLevelOf['country'], 'region');
    expect(SessionState.childLevelOf['area'], 'parish');
    expect(SessionState.childLevelOf['parish'], isNull);
  });

  testWidgets('tapping a unit opens its dashboard drill-down', (tester) async {
    await pumpUnits(
      tester,
      units: <Map<String, Object?>>[
        unitJson(id: 'ng', name: 'Nigeria', level: 'country', path: 'ng'),
      ],
      extra: <String, Object? Function(ApiRequest)>{
        // The shape the server actually sent when tapping Abuja Region did
        // nothing: bare `id` plus snake_case counts. The fake used to answer
        // camelCase (`unitId`), which is why green tests hid a dead tap.
        'GET /org-units/ng/stats': (ApiRequest _) => <String, Object?>{
          'id': 'ng',
          'level': 'country',
          'name': 'Nigeria',
          'path': 'ng',
          'direct_converts': 4,
          'total_converts': 252,
          'direct_members': 4,
          'total_members': 252,
          'by_stage': null,
        },
      },
    );

    await tester.tap(find.text('Nigeria'));
    // Navigation is async (stats first); step the clock instead of settling,
    // because the drill-down's own loaders keep a spinner alive until their
    // (unregistered, 404ing) dashboard calls land as errors.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(DrilldownScreen), findsOneWidget);
    expect(
      tester
          .widget<DrilldownScreen>(find.byType(DrilldownScreen))
          .unit
          .totalConverts,
      252,
    );
  });

  testWidgets('Admin can edit a unit and the save patches its details', (
    tester,
  ) async {
    final FakeTransport transport = await pumpUnits(
      tester,
      units: <Map<String, Object?>>[
        unitJson(id: 'ng', name: 'Nigeria', level: 'country', path: 'ng'),
      ],
      extra: <String, Object? Function(ApiRequest)>{
        'PATCH /org-units/ng': (ApiRequest _) =>
            unitJson(id: 'ng', name: 'Nigeria Updated', level: 'country', path: 'ng'),
      },
    );

    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    expect(find.byKey(UnitEditSheet.saveKey), findsOneWidget);
    // Prefilled from the unit as it stands.
    expect(
      tester.widget<TextField>(find.byKey(UnitEditSheet.nameFieldKey)).controller!.text,
      'Nigeria',
    );

    await tester.enterText(
      find.byKey(UnitEditSheet.nameFieldKey),
      'Nigeria Updated',
    );
    await tester.enterText(find.byKey(UnitEditSheet.codeFieldKey), 'NG-01');
    await tester.tap(find.byKey(UnitEditSheet.saveKey));
    await tester.pumpAndSettle();

    final ApiRequest patch = transport.requestsTo('PATCH', '/org-units/ng').single;
    final Map<String, dynamic> body = patch.body! as Map<String, dynamic>;
    expect(body['name'], 'Nigeria Updated');
    expect(body['code'], 'NG-01');
    // The sheet pops on success.
    expect(find.byKey(UnitEditSheet.saveKey), findsNothing);
  });

  // One pump per test: a second pumpWidget with a fresh ProviderScope does
  // not replace the first scope's container, so two scenarios in one test
  // would silently run the first one's session twice.
  Future<void> pumpParish(
    WidgetTester tester,
    String? leaderUserId,
  ) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        'GET /org-units': (ApiRequest _) => <Object?>[
          unitJson(
            id: 'p1',
            name: 'Grace Parish',
            level: 'parish',
            path: 'ng.lag.p1',
            leaderUserId: leaderUserId,
          ),
        ],
        'GET /users': (ApiRequest _) => <Object?>[],
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        // testSession's default id is 'user-1'.
        session: testSession(role: 'PARISH_PASTOR_ADMIN'),
        child: const MaterialApp(home: UnitsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a parish leader is offered edit on the parish they lead', (
    tester,
  ) async {
    await pumpParish(tester, 'user-1');
    expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
  });

  testWidgets('a parish worker is not offered edit on the parish', (
    tester,
  ) async {
    await pumpParish(tester, 'someone-else');
    expect(find.byIcon(Icons.edit_outlined), findsNothing);
  });
}

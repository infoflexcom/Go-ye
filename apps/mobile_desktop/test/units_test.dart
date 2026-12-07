import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/session.dart';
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
      ProviderScope(
        overrides: featureOverrides(
          transport: transport,
          session: testSession(role: 'ADMIN', unitId: null, path: null),
        ),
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
      ProviderScope(
        overrides: featureOverrides(
          transport: transport,
          session: testSession(role: 'PARISH_PASTOR_ADMIN'),
        ),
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
}

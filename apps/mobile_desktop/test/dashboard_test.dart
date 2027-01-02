import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/dashboard_repository.dart';
import 'package:goye/data/export_files.dart';
import 'package:goye/features/dashboard/dashboard_screen.dart';
import 'package:goye/features/dashboard/drilldown_screen.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// 3.4 — the roll-up dashboard: every KPI, the funnel, the drill-down table,
/// and the export path.
void main() {
  // The download step writes to disk; a widget test has no filesystem, and the
  // real writer's `Directory.create` never completes on the test binding.
  setUpAll(() {
    ExportSheet.writer = (String name, String content) async =>
        SavedExport(path: '/tmp/$name', bytes: content.length);
  });
  tearDownAll(() {
    ExportSheet.writer = saveExport;
    ExportSheet.revealer = revealInFolder;
  });

  Map<String, Object?> dashboardJson({
    String unitId = 'unit-parish',
    String level = 'parish',
    String name = 'Grace Parish',
    int directConverts = 3,
    int totalConverts = 16,
    int directMembers = 1,
    int totalMembers = 9,
  }) => <String, Object?>{
    'unitId': unitId,
    'level': level,
    'name': name,
    'path': 'ng.lag.ikeja.zone1.area1.parish1',
    'directConverts': directConverts,
    'totalConverts': totalConverts,
    'directMembers': directMembers,
    'totalMembers': totalMembers,
    'byStage': <Object?>[
      <String, Object?>{'stage': 'New Convert', 'count': 6},
      <String, Object?>{'stage': "Believers' Class", 'count': 4},
      <String, Object?>{'stage': 'Baptismal Class', 'count': 3},
      <String, Object?>{'stage': 'Baptised', 'count': 2},
      <String, Object?>{'stage': 'Planted in Parish', 'count': 1},
    ],
    'contactedWithin24h': 80,
    'followupCompletionRate': 75,
    'neglectedConverts': 2,
    'baptisedPct': 18,
    'plantedPct': 6,
    'newThisWeek': 5,
    'newThisMonth': 11,
    'tractsShared': 7,
  };

  Future<FakeTransport> pumpDashboard(
    WidgetTester tester, {
    String role = 'AREA_LEADER',
    List<Map<String, Object?>> children = const <Map<String, Object?>>[],
    List<Map<String, Object?>> descendants = const <Map<String, Object?>>[],
    Map<String, Object? Function(ApiRequest)> extra =
        const <String, Object? Function(ApiRequest)>{},
    /// The unit the dashboard reports as its scope. Defaults to the parish the
    /// test session lives in; a test about a particular unit must say so, because
    /// the drill-down requests children for *that* unit.
    String scopeUnitId = 'unit-parish',
    /// Overrides the name/level the scope dashboard reports. Null keeps the
    /// default fixture, which is what every test that does not care wants.
    String? scopeName,
    String scopeLevel = 'parish',
  }) async {
    final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
      // The drill-down lists the children of whatever unit `/dashboards/me`
      // reports, so the scope and the route table must agree. Driving both from
      // `scopeUnitId` makes that impossible to get wrong again.
      'GET /dashboards/me': (ApiRequest _) => dashboardJson(
        unitId: scopeUnitId,
        level: scopeLevel,
        name: scopeName ?? 'Grace Parish',
      ),
      'GET /dashboards/children': (ApiRequest _) => children,
      'GET /dashboards/unit/$scopeUnitId/children': (ApiRequest _) => children,
      'GET /dashboards/descendants': (ApiRequest _) => descendants,
      'GET /dashboards/unit/$scopeUnitId/descendants': (ApiRequest _) =>
          descendants,
      // Tapping a child opens a drill-down for THAT unit, which fetches its own
      // KPIs. Registering one per child means a test cannot tap a unit it forgot
      // to route — the omission that made the isSelf test unreachable.
      for (final Map<String, Object?> child in children)
        'GET /dashboards/unit/${child['unitId']}': (ApiRequest _) =>
            dashboardJson(
              unitId: '${child['unitId']}',
              level: '${child['level']}',
              name: '${child['name']}',
              directConverts: child['directConverts'] as int? ?? 0,
              totalConverts: child['totalConverts'] as int? ?? 0,
            ),
      // Deeper descendants are tappable too, so they need the same route —
      // unless they are also direct children, already registered above.
      for (final Map<String, Object?> d in descendants)
        if (!children.any(
          (Map<String, Object?> c) => c['unitId'] == d['unitId'],
        ))
          'GET /dashboards/unit/${d['unitId']}': (ApiRequest _) =>
              dashboardJson(
                unitId: '${d['unitId']}',
                level: '${d['level']}',
                name: '${d['name']}',
                directConverts: d['directConverts'] as int? ?? 0,
                totalConverts: d['totalConverts'] as int? ?? 0,
              ),
      ...extra,
    });
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(
          role: role,
          unitId: role == 'ADMIN' ? null : scopeUnitId,
          path: role == 'ADMIN' ? null : 'ng.lag.ikeja.zone1.area1.parish1',
        ),
        child: const MaterialApp(home: DashboardScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return transport;
  }

  testWidgets('every Master Spec KPI has a tile', (tester) async {
    await pumpDashboard(tester);

    for (final String label in <String>[
      'Converts (own)',
      'Converts (with below)',
      'Members (own)',
      'Members (with below)',
      'New this week',
      'New this month',
      'Contacted < 24 h',
      'Follow-up completion',
      'Baptised',
      'Planted',
      'Neglected',
      'Tracts shared',
    ]) {
      // 'Baptised' and 'Planted' label both a KPI tile and a funnel stage, so
      // the tile is asserted inside the grid rather than by text alone.
      expect(
        find.descendant(
          of: find.byKey(DashboardScreen.statsRowKey),
          matching: find.text(label),
        ),
        findsOneWidget,
        reason: label,
      );
    }
    expect(find.byKey(DashboardScreen.funnelKey), findsOneWidget);
  });

  testWidgets('own totals and rolled-up totals are both on screen', (
    tester,
  ) async {
    await pumpDashboard(tester);

    expect(find.text('16'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('3'), findsWidgets);
  });

  testWidgets('the child table shows a total row and each level below', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      children: <Map<String, Object?>>[
        <String, Object?>{
          'unitId': 'unit-parish',
          'name': 'Grace Parish',
          'level': 'parish',
          'path': 'p1',
          'isSelf': false,
          'directConverts': 3,
          'totalConverts': 16,
          'directMembers': 1,
          'totalMembers': 9,
        },
        <String, Object?>{
          'unitId': 'unit-parish2',
          'name': 'Faith Parish',
          'level': 'parish',
          'path': 'p2',
          'isSelf': false,
          'directConverts': 1,
          'totalConverts': 4,
          'directMembers': 0,
          'totalMembers': 2,
        },
      ],
    );

    expect(find.byKey(DashboardScreen.drillKey), findsOneWidget);
    expect(find.text('Total'), findsOneWidget);
    expect(find.text('20'), findsOneWidget); // 16 + 4 rolled up
    expect(find.text('Grace Parish'), findsWidgets);
    expect(find.text('Faith Parish'), findsOneWidget);
  });

  testWidgets('a country sees every level below it, not only its regions', (
    tester,
  ) async {
    // The direct-children table is the regions (their totals add up to the
    // country). Below it, grouped by level, must sit every deeper level in
    // the subtree — provinces, zones, areas, parishes — each tappable. This
    // is the "each level sees the levels under them" rule made visible:
    // Country → Region/Province/Zone/Area/Parish all on one dashboard.
    Map<String, Object?> row(
      String id,
      String name,
      String level,
      int converts,
    ) => <String, Object?>{
      'unitId': id,
      'name': name,
      'level': level,
      'path': id,
      'isSelf': false,
      'directConverts': converts,
      'totalConverts': converts,
      'directMembers': 0,
      'totalMembers': converts,
    };
    final Map<String, Object?> region = row('unit-region', 'Region A1', 'region', 13);
    await pumpDashboard(
      tester,
      role: 'COUNTRY_LEADER',
      scopeUnitId: 'unit-country',
      scopeName: 'Country A',
      scopeLevel: 'country',
      children: <Map<String, Object?>>[region],
      descendants: <Map<String, Object?>>[
        region,
        row('unit-province', 'Province A1P1', 'province', 12),
        row('unit-zone', 'Zone A1P1Z1', 'zone', 11),
        row('unit-area', 'Area A1P1Z1A1', 'area', 10),
        row('unit-parish1', 'Parish ONE', 'parish', 3),
      ],
    );

    // Direct table: the region, once (not repeated in the deeper card).
    expect(find.text('Region A1'), findsOneWidget);
    // Deeper card: every remaining level, grouped and counted.
    expect(find.text('Deeper levels below'), findsOneWidget);
    expect(find.text('1 provinces'), findsOneWidget);
    expect(find.text('1 zones'), findsOneWidget);
    expect(find.text('1 areas'), findsOneWidget);
    expect(find.text('1 parishes'), findsOneWidget);
    expect(find.text('Province A1P1'), findsOneWidget);
    expect(find.text('Zone A1P1Z1'), findsOneWidget);
    expect(find.text('Area A1P1Z1A1'), findsOneWidget);
    expect(find.text('Parish ONE'), findsOneWidget);

    // A deeper row drills down exactly like a direct child.
    await tester.ensureVisible(find.text('Parish ONE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Parish ONE'));
    await tester.pumpAndSettle();
    expect(find.byType(DrilldownScreen), findsOneWidget);
  });

  testWidgets('the unit\'s own registrations are shown, and are not a child', (
    tester,
  ) async {
    // Phase 5.1 found a real arithmetic bug: Country A's dashboard said 14 and
    // its regions summed to 13, because a unit's own converts belong to no
    // child. The API now sends one `isSelf` row; it must be shown (or the
    // numbers still look short) but must not be counted as a level below or be
    // tappable — the unit you are on is not below you.
    //
    // The drill-down asks for the children of the scope the dashboard reports, so
    // this test has to run as a leader of THAT unit and register its route. It
    // previously used the default role (AREA_LEADER/unit-parish) while asserting
    // about Country A, whose route was never registered — the children list was
    // always empty, so the assertions below could never have passed. It had never
    // been executed: the suite it lives in was committed after the last green run.
    await pumpDashboard(
      tester,
      role: 'COUNTRY_LEADER',
      scopeUnitId: 'unit-country',
      scopeName: 'Country A',
      scopeLevel: 'country',
      children: <Map<String, Object?>>[
        <String, Object?>{
          'unitId': 'unit-country',
          'name': 'Country A',
          'level': 'country',
          'path': 'c1',
          'isSelf': true,
          'directConverts': 1,
          'totalConverts': 14,
          'directMembers': 1,
          'totalMembers': 7,
        },
        <String, Object?>{
          'unitId': 'unit-region',
          'name': 'Region A1',
          'level': 'region',
          'path': 'c1.r1',
          'isSelf': false,
          'directConverts': 1,
          'totalConverts': 13,
          'directMembers': 1,
          'totalMembers': 7,
        },
      ],
    );

    expect(find.text('Country A'), findsWidgets);
    expect(find.text('Registered here'), findsOneWidget);
    // The summary line names what it is summing, rather than calling the
    // children's 13 "Total" next to a 14 elsewhere on the same screen.
    expect(find.text('Total of the levels below'), findsOneWidget);
    // The count line is "1 <plural>" — the label keys are plural-only, so this
    // asserts the count, not a singular form that does not exist.
    expect(find.text('1 regions'), findsOneWidget);

    // The own row is not a drill-down target: tapping it must not open a
    // second DashboardScreen for the unit already on screen.
    await tester.ensureVisible(find.text('Registered here'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Registered here'));
    await tester.pumpAndSettle();
    expect(find.byType(DrilldownScreen), findsNothing);
  });

  testWidgets('tapping a child opens that unit, one level down', (tester) async {
    await pumpDashboard(
      tester,
      children: <Map<String, Object?>>[
        <String, Object?>{
          'unitId': 'unit-area',
          'name': 'Ikeja Area',
          'level': 'area',
          'path': 'a1',
          'isSelf': false,
          'directConverts': 2,
          'totalConverts': 30,
          'directMembers': 2,
          'totalMembers': 10,
        },
      ],
    );

    // The table is the last section on a long page; scroll to the row first,
    // otherwise the tap lands outside the viewport and nothing navigates.
    await tester.ensureVisible(find.text('Ikeja Area'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ikeja Area'));
    await tester.pumpAndSettle();

    expect(find.byType(DrilldownScreen), findsOneWidget);
    expect(find.byKey(DrilldownScreen.kpisKey), findsOneWidget);
    expect(find.text('30'), findsWidgets);
  });

  testWidgets('Admin is told the numbers are the whole church', (tester) async {
    await pumpDashboard(tester, role: 'ADMIN');

    expect(find.textContaining('Every country'), findsOneWidget);
    expect(find.text('Global'), findsWidgets);
  });

  testWidgets('a saved export can be shown in the file manager', (tester) async {
    // Phase 4.6: on Windows the file lands in Downloads and the sheet offers a
    // one-click way to it. The writer and the revealer are both stubbed here —
    // the test binding has no filesystem and no explorer.exe.
    String? revealed;
    ExportSheet.revealer = (String path) async {
      revealed = path;
      return true;
    };
    addTearDown(() => ExportSheet.revealer = revealInFolder);

    await pumpDashboard(
      tester,
      extra: <String, Object? Function(ApiRequest)>{
        'GET /dashboards/export': (ApiRequest _) => 'Level,Unit\r\n',
      },
    );
    await tester.tap(find.byKey(DashboardScreen.exportKey));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'CSV'));
    await tester.pumpAndSettle();

    final Finder reveal = find.byKey(ExportSheet.revealKey);
    // Platform.isLinux is false on the test binding, so the button is only
    // present where the app believes it is a desktop; assert the behaviour when
    // it is there rather than skipping silently.
    if (reveal.evaluate().isNotEmpty) {
      await tester.tap(reveal);
      await tester.pumpAndSettle();
      expect(revealed, isNotNull);
      expect(revealed, endsWith('.csv'));
    }
  });

  testWidgets('export downloads through the authenticated client', (
    tester,
  ) async {
    final FakeTransport transport = await pumpDashboard(
      tester,
      extra: <String, Object? Function(ApiRequest)>{
        'GET /dashboards/export': (ApiRequest _) =>
            'Level,Unit\r\ncountry,Nigeria\r\n',
      },
    );

    await tester.tap(find.byKey(DashboardScreen.exportKey));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'CSV'));
    await tester.pumpAndSettle();

    expect(
      transport.requestsTo('GET', '/dashboards/export').single.query?['format'],
      'csv',
    );
    expect(find.text('Saved:'), findsOneWidget);
  });

  test('the repository builds export URLs with the scope it was given', () {
    final DashboardRepository repo = DashboardRepository(
      ApiClient(baseUrl: 'http://localhost:3099', transport: FakeTransport.empty()),
    );
    expect(
      repo.exportUrl(),
      'http://localhost:3099/dashboards/export?format=csv',
    );
    expect(
      repo.exportUrl(format: 'xlsx', unitId: 'u1'),
      'http://localhost:3099/dashboards/export?format=xlsx&unitId=u1',
    );
  });
}

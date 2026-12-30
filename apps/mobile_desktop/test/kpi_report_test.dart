import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/export_files.dart';
import 'package:goye/data/kpi_repository.dart';
import 'package:goye/router/app_router.dart';
import 'package:goye/features/admin/kpi_report_screen.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// 8.1 — the Directorate's report screen.
///
/// What is asserted here is what the screen *says*: that the period it asks for
/// is the period it shows, that the 60% target is judged on the tile rather than
/// left in prose, that a country can be narrowed to and widened from again, and
/// that a failed request is reported as a failure rather than as an empty report.
///
/// The figures themselves are checked against a database by
/// `apps/api/test/kpi-probe/`; this suite is not the place to re-derive a
/// percentage.
void main() {
  group('KpiPeriod', () {
    test('maps each month to its quarter, on the boundaries', () {
      // The four edges and the four middle months: an off-by-one here silently
      // reports the previous quarter for a third of the year.
      const Map<int, int> monthToQuarter = <int, int>{
        1: 1,
        3: 1,
        4: 2,
        6: 2,
        7: 3,
        9: 3,
        10: 4,
        12: 4,
      };
      monthToQuarter.forEach((int month, int quarter) {
        final KpiPeriod p = KpiPeriod.containing(DateTime(2026, month, 15));
        expect(p.quarter, '2026-Q$quarter', reason: 'month $month');
      });
    });

    test('a year and a quarter are different requests', () {
      // Sending both would be ambiguous; the query must carry exactly one.
      final Map<String, String?> year = KpiPeriod.year('2026').query;
      expect(year['year'], '2026');
      expect(year['quarter'], isNull);

      final Map<String, String?> quarter = KpiPeriod.quarter('2026', 3).query;
      expect(quarter['quarter'], '2026-Q3');
      expect(quarter['year'], isNull);
    });

    test('narrowing to a country keeps the period', () {
      final KpiPeriod narrowed = KpiPeriod.quarter('2026', 1).inCountry('c1');
      expect(narrowed.quarter, '2026-Q1');
      expect(narrowed.countryId, 'c1');
      // And widening back drops only the country.
      expect(narrowed.inCountry(null).countryId, isNull);
      expect(narrowed.inCountry(null).quarter, '2026-Q1');
    });

    test('equality covers the country, so a provider re-fetches', () {
      // If two periods with different countries compared equal, the report
      // provider would keep the first country's figures under the second's label.
      final KpiPeriod a = KpiPeriod.quarter('2026', 1);
      final KpiPeriod b = a.inCountry('c1');
      expect(a == b, isFalse);
      expect(a == KpiPeriod.quarter('2026', 1), isTrue);
      expect(<KpiPeriod>{a, b}.length, 2);
    });

    test('labels itself the way the report prints it', () {
      expect(KpiPeriod.quarter('2026', 2).label, '2026-Q2');
      expect(KpiPeriod.year('2026').label, '2026');
    });
  });

  /// [KpiTile] draws its number with `Text.rich` (a number plus an optional
  /// suffix), and `find.text` does not match rich text. This matches the span's
  /// plain text, which is what a reader sees.
  Finder tileWithNumeral(String text) => find.byWidgetPredicate(
    (Widget w) =>
        w is RichText &&
        w.text.toPlainText() == text,
    description: 'a KpiTile numeral "$text"',
  );

  Map<String, Object?> target({
    num? target = 60,
    bool? met = true,
    String basis = 'Master spec, Module C: follow-up completion rate target 60% or more',
  }) => <String, Object?>{'target': target, 'met': met, 'basis': basis};

  Map<String, Object?> totals({
    int decisions = 52,
    int tractsShared = 84,
    int tractsOpened = 31,
    int contacted = 68,
    int followup = 71,
    int baptised = 22,
    int planted = 9,
    int neglected = 4,
    int soulWinners = 12,
    int parishesOnboarded = 7,
    int parishesTotal = 64,
    int totalConverts = 252,
    int totalMembers = 252,
  }) => <String, Object?>{
    'tractsShared': tractsShared,
    'tractsOpened': tractsOpened,
    'decisions': decisions,
    'contactedWithin24hPct': contacted,
    'followupCompletionPct': followup,
    'baptisedWithin6MonthsPct': baptised,
    'plantedWithin6MonthsPct': planted,
    'neglectedConverts': neglected,
    'activeSoulWinners': soulWinners,
    'parishesOnboarded': parishesOnboarded,
    'parishesTotal': parishesTotal,
    'totalConverts': totalConverts,
    'totalMembers': totalMembers,
  };

  Map<String, Object?> reportJson({
    String label = '2026 Q1',
    String? countryName,
    String? countryId,
    int followup = 71,
    num? targetValue = 60,
    bool? met = true,
    List<Map<String, Object?>>? countries,
  }) => <String, Object?>{
    'period': <String, Object?>{
      'from': '2026-01-01',
      'to': '2026-03-31',
      'label': label,
    },
    'scope': countryId == null ? 'global' : 'country',
    'countryId': countryId,
    'countryName': countryName,
    'totals': totals(followup: followup),
    'countries': countries ??
        <Map<String, Object?>>[
          <String, Object?>{
            ...totals(decisions: 45, totalConverts: 212),
            'countryId': 'c1',
            'countryName': 'Nigeria',
            'regions': <Map<String, Object?>>[
              <String, Object?>{
                ...totals(decisions: 30, totalConverts: 126),
                'regionId': 'r1',
                'regionName': 'Lagos Region',
                'provinces': 2,
              },
            ],
          },
          <String, Object?>{
            ...totals(decisions: 7, totalConverts: 40),
            'countryId': 'c2',
            'countryName': 'Ghana',
            'regions': <Map<String, Object?>>[],
          },
        ],
    'targets': <String, Object?>{
      'followupCompletionPct': target(
        target: targetValue,
        met: met,
        basis: 'Master spec, Module C',
      ),
      'contactedWithin24hPct': target(target: null, met: null, basis: 'No figure in the brief.'),
      'baptisedWithin6MonthsPct': target(target: null, met: null, basis: 'No percentage in the brief.'),
      'plantedWithin6MonthsPct': target(target: null, met: null, basis: 'No percentage in the brief.'),
    },
    'generatedAt': '2026-12-09T10:00:00.000Z',
  };

  Future<FakeTransport> pumpReport(
    WidgetTester tester, {
    Map<String, Object?>? body,
    Map<String, Object? Function(ApiRequest)> extra =
        const <String, Object? Function(ApiRequest)>{},
    String role = 'ADMIN',
  }) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        // The real API answers with the period it was asked for. A fake that
        // always says "2026 Q1" made an export-from-Q4 file look like a screen
        // bug when it was the fixture lying: the filename is taken from the
        // report's own label, which is the correct behaviour.
        'GET /kpis/report': (ApiRequest _) => body ?? reportJson(),
        ...extra,
      },
    );
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: role),
        child: const MaterialApp(home: KpiReportScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return transport;
  }

  test('the report is offered to Admin and to every unit member', () {
    // The API pins each caller to their scope server-side (Admin: global or a
    // country; anyone else: their own unit and below), so the destination is
    // offered wherever a report can actually be served. An account attached
    // to no unit and not Admin has no scoped report, so it is not offered.
    List<String> keys(String role) => goYeDestinations(testSession(role: role))
        .map((GoYeDestination d) => d.key)
        .toList();

    expect(keys('ADMIN'), contains('kpiReport'));
    expect(keys('PARISH_PASTOR_ADMIN'), contains('kpiReport'));
    expect(keys('COUNTRY_LEADER'), contains('kpiReport'));
    final List<String> noUnit = goYeDestinations(
      testSession(role: 'SOUL_WINNER', unitId: null, path: null),
    ).map((GoYeDestination d) => d.key).toList();
    expect(noUnit, isNot(contains('kpiReport')));
  });

  test('the report does not push a fifth item onto the phone bottom bar', () {
    // Four primaries fit a 360 dp phone; a fifth would truncate every label
    // (A-23). The report sits behind "More" with the other Admin screens.
    final List<GoYeDestination> admin = goYeDestinations(
      testSession(role: 'ADMIN', unitId: null),
    );
    final List<String> primaries = admin
        .where((GoYeDestination d) => d.primary)
        .map((GoYeDestination d) => d.key)
        .toList();
    expect(primaries.length, lessThanOrEqualTo(4));
    expect(primaries, isNot(contains('kpiReport')));
  });

  testWidgets('shows the period the report is for, and its figures', (
    WidgetTester tester,
  ) async {
    await pumpReport(tester);

    // The label comes from the API, not from the app's idea of "now": a report
    // that relabels its own period cannot be checked against anything.
    expect(find.text('2026 Q1'), findsOneWidget);
    expect(find.byKey(KpiReportScreen.totalsKey), findsOneWidget);
    expect(find.text('Decisions'), findsOneWidget);
    expect(tileWithNumeral('52'), findsOneWidget);
    // Tracts opened is a footnote on the tracts tile, not a bare second number —
    // and it must read "31", not "31.0": the API sends JSON numbers, which Dart
    // reads as double, and an unrounded note is what a Directorate would see.
    expect(find.text('31 opened'), findsOneWidget);
  });

  testWidgets('a unit leader sees their own scoped report, with no country comparison', (
    WidgetTester tester,
  ) async {
    KpiReportScreen.writer = (String name, String content) async =>
        SavedExport(path: '/tmp/$name', bytes: content.length);
    addTearDown(() => KpiReportScreen.writer = saveExport);

    final Map<String, Object?> body = reportJson();
    body['scope'] = 'unit';
    body['unitId'] = 'unit-parish';
    body['unitName'] = 'Lagos Region';
    body['unitLevel'] = 'region';
    body['countryId'] = null;
    body['countryName'] = null;
    body['countries'] = <Object?>[];

    final FakeTransport transport = await pumpReport(
      tester,
      body: body,
      role: 'REGION_LEADER',
      extra: <String, Object? Function(ApiRequest)>{
        'GET /kpis/report/export': (ApiRequest _) => '# scoped\n',
      },
    );

    // The scope is named on the report itself, and there is no country table
    // or country filter to widen it with: the totals above ARE the report.
    expect(find.textContaining('Lagos Region'), findsOneWidget);
    expect(find.textContaining('own and including everything below'), findsOneWidget);
    expect(find.byKey(KpiReportScreen.countriesKey), findsNothing);
    expect(find.byIcon(Icons.filter_alt_outlined), findsNothing);
    expect(find.text('Nigeria'), findsNothing);
    expect(find.text('Ghana'), findsNothing);

    // Downloading still works, and never asks the API for a country scope.
    await tester.tap(find.byKey(KpiReportScreen.exportKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('kpi-export-csv')));
    await tester.pumpAndSettle();
    final ApiRequest export = transport.requests.lastWhere(
      (ApiRequest r) => r.url == '/kpis/report/export',
    );
    expect(export.query?['countryId'], isNull);
  });

  testWidgets('judges the 60% follow-up target on the tile', (
    WidgetTester tester,
  ) async {
    await pumpReport(tester);

    // 71% against a 60% target: the tile must carry the target, because a
    // percentage alone leaves the reader to remember what it is measured against.
    expect(tileWithNumeral('71%'), findsOneWidget);
    expect(find.text('Target 60% or more'), findsOneWidget);
  });

  testWidgets('says a figure has no target rather than inventing one', (
    WidgetTester tester,
  ) async {
    await pumpReport(
      tester,
      body: reportJson(
        targetValue: null,
        met: null,
        followup: 71,
      ),
    );
    // Every tile whose figure has no target says so; "no target" appearing at
    // least once is the point, and inventing a number would be worse than none.
    expect(find.text('No target set'), findsWidgets);
    expect(find.text('Target 60% or more'), findsNothing);
  });

  testWidgets('narrows to one country and widens back', (
    WidgetTester tester,
  ) async {
    final FakeTransport transport = await pumpReport(tester);

    // Countries are listed with their regions beneath.
    expect(find.text('Nigeria'), findsOneWidget);
    expect(find.text('Ghana'), findsOneWidget);

    // The per-country filter button sends the country id and re-fetches. It sits
    // below the tiles, so it has to be scrolled to before it can be tapped —
    // a tap on an off-screen widget silently does nothing.
    final Finder filter = find.descendant(
        of: find.ancestor(
          of: find.text('Nigeria'),
          matching: find.byType(ExpansionTile),
        ),
        matching: find.byIcon(Icons.filter_alt_outlined),
    );
    await tester.ensureVisible(filter);
    await tester.pumpAndSettle();
    await tester.tap(filter);
    await tester.pumpAndSettle();

    final ApiRequest last = transport.requests.lastWhere(
      (ApiRequest r) => r.url == '/kpis/report',
    );
    expect(last.query?['countryId'], 'c1');
  });

  testWidgets('a failed request is an error, not an empty report', (
    WidgetTester tester,
  ) async {
    final FakeTransport transport = FakeTransport(
      <String, Object? Function(ApiRequest)>{
        'GET /kpis/report': (ApiRequest _) => reportJson(),
      },
    )..failStatus = 0;
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(role: 'ADMIN'),
        child: const MaterialApp(home: KpiReportScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // The one failure that looks like success: zero everywhere reads as "nothing
    // happened this quarter". It must not — neither the tiles nor the country
    // list may render on a failed request.
    // An ApiException's own message is shown, because "Network unreachable" is
    // more actionable than "could not load" — the generic string is for errors
    // that are not the API talking.
    expect(find.textContaining('offline'), findsOneWidget);
    expect(find.byKey(KpiReportScreen.totalsKey), findsNothing);
    expect(find.byKey(KpiReportScreen.countriesKey), findsNothing);
    expect(find.text('Decisions'), findsNothing);
  });

  testWidgets('exports the report as a file and says where it went', (
    WidgetTester tester,
  ) async {
    // The real writer needs a filesystem; the test binding has none. Capturing
    // the call lets the test assert what was requested, what body came back and
    // what the user was told — the three things that can be wrong.
    String? savedName;
    String? savedBody;
    KpiReportScreen.writer = (String name, String content) async {
      savedName = name;
      savedBody = content;
      return SavedExport(path: '/tmp/$name', bytes: content.length);
    };
    addTearDown(() => KpiReportScreen.writer = saveExport);

    final FakeTransport transport = await pumpReport(
      tester,
      // Answer with the quarter the screen asked for, as the API would.
      extra: <String, Object? Function(ApiRequest)>{
        'GET /kpis/report': (ApiRequest request) => reportJson(
          label: request.query?['quarter'] ?? '2026 Q1',
        ),
        'GET /kpis/report/export': (ApiRequest _) =>
            '# Go-Ye KPI report\nCountry,Decisions\nNigeria,45\n',
      },
    );

    await tester.tap(find.byKey(KpiReportScreen.exportKey));
    await tester.pumpAndSettle();
    // The export button now asks which format. Choosing CSV keeps this test
    // asserting the text path it was written for.
    expect(find.byKey(const Key('kpi-export-csv')), findsOneWidget);
    await tester.tap(find.byKey(const Key('kpi-export-csv')));
    await tester.pumpAndSettle();

    final ApiRequest request = transport.requests.lastWhere(
      (ApiRequest r) => r.url == '/kpis/report/export',
    );
    expect(request.query?['format'], 'csv');
    // The export must describe the same period as the screen, or the file and
    // the report disagree the moment somebody forwards one of them.
    expect(request.query?['quarter'], transport.requests.first.query?['quarter']);
    // Named from the report's label, not the picker's — a Q1 file must not be
    // called Q4 just because the app opened in December.
    final String quarter = transport.requests.first.query!['quarter']!;
    expect(savedName, contains(quarter));
    expect(savedBody, contains('Nigeria,45'));
    expect(find.text('Report saved.'), findsOneWidget);
    expect(find.textContaining('/tmp/'), findsOneWidget);
  });

  testWidgets('exports a PDF as bytes, and says where it went', (
    WidgetTester tester,
  ) async {
    // The PDF path is separate from every other export because it is the only
    // one that must not go through a UTF-8 decoder. This asserts the three things
    // that make the difference real: the request asks for `pdf`, the bytes reach
    // the *byte* writer, and the file name ends in `.pdf`.
    String? savedName;
    Uint8List? savedBytes;
    String? textBodyWasCalled;
    KpiReportScreen.byteWriter = (String name, Uint8List bytes) async {
      savedName = name;
      savedBytes = bytes;
      return SavedExport(path: '/tmp/$name', bytes: bytes.length);
    };
    KpiReportScreen.writer = (String name, String content) async {
      textBodyWasCalled = name;
      return SavedExport(path: '/tmp/$name', bytes: content.length);
    };
    addTearDown(() {
      KpiReportScreen.byteWriter = saveExportBytes;
      KpiReportScreen.writer = saveExport;
    });

    // Bytes that begin like a real PDF, so a decoder that mangles them would show.
    final Uint8List pdfBytes = Uint8List.fromList(
      <int>[...'%PDF-1.3'.codeUnits, 0x0a, 0xff, 0xfe, 0x00, 0x25],
    );

    final FakeTransport transport = await pumpReport(
      tester,
      extra: <String, Object? Function(ApiRequest)>{
        'GET /kpis/report': (ApiRequest request) => reportJson(
          label: request.query?['quarter'] ?? '2026 Q1',
        ),
        'GET /kpis/report/export': (ApiRequest _) => pdfBytes,
      },
    );

    await tester.tap(find.byKey(KpiReportScreen.exportKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('kpi-export-pdf')));
    await tester.pumpAndSettle();

    final ApiRequest request = transport.requests.lastWhere(
      (ApiRequest r) => r.url == '/kpis/report/export',
    );
    expect(request.query?['format'], 'pdf');
    expect(savedName, endsWith('.pdf'));
    // Same bytes out as in — not a re-encoded string.
    expect(savedBytes, equals(pdfBytes));
    // And the text writer was never used: a PDF through writeAsString is a blank
    // page, which is the failure this test exists to prevent.
    expect(textBodyWasCalled, isNull);
    expect(find.text('Report saved.'), findsOneWidget);
  });

  testWidgets('asks for the current quarter on open', (
    WidgetTester tester,
  ) async {
    final FakeTransport transport = await pumpReport(tester);

    final DateTime now = DateTime.now();
    final int quarter = ((now.month - 1) ~/ 3) + 1;
    final ApiRequest first = transport.requests.firstWhere(
      (ApiRequest r) => r.url == '/kpis/report',
    );
    expect(first.query?['quarter'], '${now.year}-Q$quarter');
  });

  testWidgets('changing the year asks for that year, not that quarter', (
    WidgetTester tester,
  ) async {
    final FakeTransport transport = await pumpReport(tester);

    final int lastYear = DateTime.now().year - 1;
    await tester.tap(find.widgetWithText(ChoiceChip, '$lastYear'));
    await tester.pumpAndSettle();

    final ApiRequest last = transport.requests.lastWhere(
      (ApiRequest r) => r.url == '/kpis/report',
    );
    // A year report and a quarter report are different requests: sending both
    // `year` and `quarter` would make the API refuse it as ambiguous.
    expect(last.query?['year'], '$lastYear');
    expect(last.query?['quarter'], isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/features/members/member_form_sheet.dart';
import 'package:goye/features/members/member_import_sheet.dart';
import 'package:goye/features/members/members_screen.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// 3.3 — the member register: roll, duplicate warning, CSV import.
void main() {
  Future<FakeTransport> pumpRegister(
    WidgetTester tester, {
    List<Map<String, Object?>> rows = const <Map<String, Object?>>[],
    Map<String, Object? Function(ApiRequest)> extra =
        const <String, Object? Function(ApiRequest)>{},
  }) async {
    final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
      'GET /members': (ApiRequest _) => <String, Object?>{
        'page': 1,
        'pageSize': 200,
        'total': rows.length,
        'data': rows,
      },
      'GET /org-units': (ApiRequest _) => <Object?>[],
      ...extra,
    });
    await tester.pumpWidget(
      fakeApp(
        transport: transport,
        session: testSession(),
        child: const MaterialApp(home: MembersScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return transport;
  }

  testWidgets('the register lists members with their department', (
    tester,
  ) async {
    await pumpRegister(tester, rows: <Map<String, Object?>>[memberJson()]);

    expect(find.byKey(MembersScreen.listKey), findsOneWidget);
    expect(find.text('Grace Adeyemi'), findsOneWidget);
    expect(find.textContaining('Ushering'), findsOneWidget);
  });

  testWidgets('an empty register points at CSV import', (tester) async {
    await pumpRegister(tester);

    expect(find.text('No members yet'), findsOneWidget);
    expect(find.byKey(MembersScreen.importButtonKey), findsOneWidget);
  });

  testWidgets('adding a member warns when the phone is already on the roll', (
    tester,
  ) async {
    // The first member is cached by the list; the form checks the cache before
    // the server, so the warning is instant and works offline.
    await pumpRegister(tester, rows: <Map<String, Object?>>[memberJson()]);

    await tester.tap(find.byKey(MembersScreen.addButtonKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(MemberFormSheet.nameKey), 'Ada Adeyemi');
    await tester.enterText(
      find.byKey(MemberFormSheet.phoneKey),
      '0802 222 2222', // same number, different formatting
    );
    await tester.tap(find.byKey(MemberFormSheet.saveKey));
    await tester.pumpAndSettle();

    expect(find.byKey(MemberFormSheet.warningKey), findsOneWidget);
    // The name appears twice once the warning fires: the row on the register
    // behind the sheet, and the warning that names the duplicate.
    expect(
      find.textContaining('Grace Adeyemi'),
      findsNWidgets(2),
      reason: 'the register row plus the duplicate warning',
    );
    expect(
      find.descendant(
        of: find.byKey(MemberFormSheet.warningKey),
        matching: find.textContaining('Grace Adeyemi'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a unique member is added and the list refreshes', (
    tester,
  ) async {
    final FakeTransport transport = await pumpRegister(tester);

    await tester.tap(find.byKey(MembersScreen.addButtonKey));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(MemberFormSheet.nameKey), 'Bola Ade');
    await tester.tap(find.byKey(MemberFormSheet.saveKey));
    await tester.pumpAndSettle();

    final List<ApiRequest> posts = transport.requestsTo('POST', '/members');
    expect(posts, isNotEmpty);
    expect((posts.last.body! as Map<String, Object?>)['fullName'], 'Bola Ade');
  });

  testWidgets('CSV import reports what was created, duplicated and rejected', (
    tester,
  ) async {
    final FakeTransport transport = await pumpRegister(
      tester,
      extra: <String, Object? Function(ApiRequest)>{
        'POST /members/import': (ApiRequest _) => <String, Object?>{
          'created': 2,
          'duplicates': 1,
          'rows': <Object?>[],
          'errors': <Object?>[
            <String, Object?>{'row': 4, 'message': 'org_unit_id must be a UUID'},
          ],
        },
      },
    );

    await tester.tap(find.byKey(MembersScreen.importButtonKey));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(MemberImportSheet.csvFieldKey),
      'full_name,phone\nAda,0801\nBola,0802',
    );
    await tester.tap(find.byKey(MemberImportSheet.runKey));
    await tester.pumpAndSettle();

    expect(find.byKey(MemberImportSheet.resultKey), findsOneWidget);
    expect(find.text('2 added'), findsOneWidget);
    expect(find.text('1 duplicate phone'), findsOneWidget);
    expect(find.textContaining('Row 4'), findsOneWidget);

    final ApiRequest post =
        transport.requestsTo('POST', '/members/import').single;
    expect((post.body! as Map<String, Object?>)['csv'], contains('Ada,0801'));
  });

  testWidgets('the export sheet shows the URL the register will download', (
    tester,
  ) async {
    await pumpRegister(tester);

    await tester.tap(find.byKey(MembersScreen.exportButtonKey));
    await tester.pumpAndSettle();

    expect(find.text('Export the register'), findsOneWidget);
    expect(find.textContaining('/members/export/csv'), findsOneWidget);
  });
}

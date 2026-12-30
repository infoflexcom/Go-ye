import 'package:flutter_test/flutter_test.dart';
import 'package:goye_api/goye_api.dart';

/// The API is not consistent about key casing: rows that come straight out of
/// SQL reach the wire under their column names (`full_name`), while computed
/// aliases are camelCase (`totalConverts`). The generated models must read both,
/// or half the screens quietly render empty — a failure mode that looks like
/// "the app has no data" rather than like a bug.
void main() {
  test('a convert decodes from SQL column names', () {
    final ConvertModel c = ConvertModel.fromJson(<String, dynamic>{
      'id': 'c1',
      'full_name': 'Ada Obi',
      'phone': '+2348011111111',
      'gender': 'female',
      'age_range': '25-34',
      'address': '12 Main St',
      'stage': 'New Convert',
      'status': 'active',
      'version': 3,
      'owner_org_unit_id': 'unit-1',
      'assigned_parish_id': null,
      'assigned_followup_user_id': null,
      'decision_date': '2026-12-01T00:00:00.000Z',
      'language': 'EN',
      'notes': null,
      'consent_given': true,
      'created_at': '2026-12-01T10:00:00.000Z',
      'updated_at': '2026-12-01T10:00:00.000Z',
      'owner_unit_name': 'Grace Parish',
    });

    expect(c.fullName, 'Ada Obi');
    expect(c.ownerOrgUnitId, 'unit-1');
    expect(c.consentGiven, isTrue);
    // Phase 4.2's version is part of the contract; decoding must keep it.
    expect(c.version, 3);
    expect(c.ownerUnitName, 'Grace Parish');
  });

  test('a convert also decodes from camelCase (DTO round-trip)', () {
    final ConvertModel c = ConvertModel.fromJson(<String, dynamic>{
      'id': 'c1',
      'fullName': 'Ada Obi',
      'stage': 'New Convert',
      'status': 'active',
      'version': 3,
      'ownerOrgUnitId': 'unit-1',
      'decisionDate': '2026-12-01T00:00:00.000Z',
      'consentGiven': true,
      'createdAt': '2026-12-01T10:00:00.000Z',
      'updatedAt': '2026-12-01T10:00:00.000Z',
    });

    expect(c.fullName, 'Ada Obi');
  });

  test('a member and a task decode from SQL column names', () {
    final MemberModel m = MemberModel.fromJson(<String, dynamic>{
      'id': 'm1',
      'full_name': 'Grace Adeyemi',
      'phone': '+2348022222222',
      'email': null,
      'gender': 'female',
      'date_of_birth': null,
      'address': null,
      'marital_status': 'married',
      'department': 'Ushering',
      'date_joined': '2021-03-03',
      'org_unit_id': 'unit-1',
      'owner_unit_name': 'Grace Parish',
      'is_active': true,
      'version': 2,
      'created_at': '2021-03-03T10:00:00.000Z',
      'updated_at': '2021-03-03T10:00:00.000Z',
    });
    expect(m.fullName, 'Grace Adeyemi');
    expect(m.isActive, isTrue);

    final FollowupTaskModel t = FollowupTaskModel.fromJson(<String, dynamic>{
      'id': 't1',
      'convert_id': 'c1',
      'convert_name': 'Ada Obi',
      'kind': 'call',
      'due_at': '2026-12-08T00:00:00.000Z',
      'status': 'pending',
      'escalation_level': 0,
      'overdue': false,
      'org_unit_id': 'unit-1',
    });
    expect(t.convertName, 'Ada Obi');
    expect(t.escalationLevel, 0);
  });

  test('computed dashboard aliases stay camelCase while SQL rows do not', () {
    final DashboardModel d = DashboardModel.fromJson(<String, dynamic>{
      'unitId': 'u1',
      'level': 'parish',
      'name': 'Grace Parish',
      'path': 'p1',
      'directConverts': 3,
      'totalConverts': 16,
      'directMembers': 1,
      'totalMembers': 9,
      'byStage': <Object?>[
        <String, Object?>{'stage': 'New Convert', 'count': 6},
      ],
      'contactedWithin24h': 80,
      'followupCompletionRate': 75,
      'neglectedConverts': 2,
      'baptisedPct': 18,
      'plantedPct': 6,
      'newThisWeek': 5,
      'newThisMonth': 11,
      'tractsShared': 7,
    });

    expect(d.totalConverts, 16);
    expect(d.byStage.single.stage, 'New Convert');
  });

  test('unit stats decode from the server’s bare id and from unit_id', () {
    // Regression for the inert Abuja Region tap: the stats SQL selected
    // `o.id` while the model only read `unitId`/`unit_id`, so parsing threw
    // on every real response. The server now aliases to `unit_id`; the client
    // accepts all three spellings so either side can move first.
    final UnitStatsModel bare = UnitStatsModel.fromJson(<String, dynamic>{
      'id': 'abuja-1',
      'level': 'region',
      'name': 'Abuja Region',
      'path': 'ng.abuja',
      'direct_converts': 2,
      'total_converts': 126,
      'direct_members': 3,
      'total_members': 126,
      'by_stage': null,
    });
    expect(bare.unitId, 'abuja-1');
    expect(bare.totalConverts, 126);

    final UnitStatsModel aliased = UnitStatsModel.fromJson(<String, dynamic>{
      'unit_id': 'abuja-1',
      'level': 'region',
      'name': 'Abuja Region',
      'path': 'ng.abuja',
      'direct_converts': 2,
      'total_converts': 126,
      'direct_members': 3,
      'total_members': 126,
    });
    expect(aliased.unitId, 'abuja-1');
    expect(aliased.directMembers, 3);
  });
}

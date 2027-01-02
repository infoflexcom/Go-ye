// ignore_for_file: use_null_aware_elements
// (the explicit `if (x != null)` reads clearer for a request body,
// and the null-aware map-entry syntax varies by analyzer version)
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../data/local_store.dart';
import '../../data/session.dart';
import '../../data/sync_providers.dart';

/// A member as the register renders it.
class MemberRow {
  const MemberRow({
    required this.id,
    required this.fullName,
    required this.orgUnitId,
    required this.isActive,
    this.phone,
    this.email,
    this.gender,
    this.address,
    this.maritalStatus,
    this.department,
    this.dateJoined,
    this.ownerUnitName,
    this.pending = false,
    this.version,
  });

  final String id;
  final String fullName;
  final String orgUnitId;
  final bool isActive;
  final String? phone;
  final String? email;
  final String? gender;
  final String? address;
  final String? maritalStatus;
  final String? department;
  final String? dateJoined;
  final String? ownerUnitName;

  /// Server edit version the row was read at (Phase 4.2), echoed back on update.
  final int? version;

  /// Saved on this device, not yet acknowledged by the server.
  final bool pending;

  factory MemberRow.fromModel(MemberModel m) => MemberRow(
    id: m.id,
    fullName: m.fullName,
    orgUnitId: m.orgUnitId,
    isActive: m.isActive,
    phone: m.phone,
    email: m.email,
    gender: m.gender,
    address: m.address,
    maritalStatus: m.maritalStatus,
    department: m.department,
    dateJoined: m.dateJoined,
    ownerUnitName: m.ownerUnitName,
    version: m.version,
  );
}

/// Member register: server reads, offline-first writes.
///
/// The register is what the roll-up dashboards count, so a member added in a
/// village with no signal must be durable *and* visible immediately. Same two
/// steps as converts: mirror into the cache, then enqueue for replay.
class MembersRepository {
  MembersRepository(this._ref);

  final Ref _ref;
  static const String _cacheKey = 'members_cache';

  ApiClient get _api => _ref.read(apiClientProvider);
  LocalStore get _store => _ref.read(localStoreProvider);

  Future<List<MemberRow>> list({
    String? unitId,
    String? search,
    int pageSize = 200,
  }) async {
    await _store.open();
    final List<MemberRow> cached = await _readCache();
    try {
      final ApiResponse<MemberPageModel> res = await _api.membersControllerList(
        unitId: unitId,
        search: (search == null || search.trim().isEmpty) ? null : search,
        pageSize: pageSize,
      );
      final List<MemberRow> fresh = res.data.data
          .map(MemberRow.fromModel)
          .toList();
      final Set<String> serverIds = fresh.map((MemberRow m) => m.id).toSet();
      final List<MemberRow> pending = cached
          .where((MemberRow m) => m.pending && !serverIds.contains(m.id))
          .toList();
      final List<MemberRow> merged = <MemberRow>[...pending, ...fresh];
      await _writeCache(merged.where((MemberRow m) => !m.pending).toList());
      return _filter(merged, search);
    } on ApiException catch (e) {
      if (e.statusCode == 0) return _filter(cached, search);
      rethrow;
    }
  }

  List<MemberRow> _filter(List<MemberRow> rows, String? search) {
    Iterable<MemberRow> out = rows;
    if (search != null && search.trim().isNotEmpty) {
      final String needle = search.trim().toLowerCase();
      out = out.where(
        (MemberRow m) =>
            m.fullName.toLowerCase().contains(needle) ||
            (m.phone ?? '').contains(needle) ||
            (m.department ?? '').toLowerCase().contains(needle),
      );
    }
    return out.toList()
      ..sort((MemberRow a, MemberRow b) => a.fullName.compareTo(b.fullName));
  }

  /// Adds a member. Succeeds locally; the server catches up when it can.
  ///
  /// Returns the duplicate-phone warning when the local cache already holds that
  /// number, so the user is warned before the server even sees the row (the API
  /// warns too — two independent nets, because a missed duplicate is a pastoral
  /// problem, not a technical one).
  Future<MemberSaveResult> create({
    required String fullName,
    required String orgUnitId,
    String? phone,
    String? email,
    String? gender,
    String? address,
    String? maritalStatus,
    String? department,
    String? dateJoined,
  }) async {
    await _store.open();
    final List<MemberRow> cached = await _readCache();
    final String? normalisedPhone = _normalise(phone);
    final MemberRow? duplicate = normalisedPhone == null
        ? null
        : cached
              .where((MemberRow m) => _normalise(m.phone) == normalisedPhone)
              .cast<MemberRow?>()
              .firstWhere((MemberRow? m) => true, orElse: () => null);

    final String clientUuid = newClientUuid();
    final Map<String, Object?> payload = <String, Object?>{
      'fullName': fullName,
      'orgUnitId': orgUnitId,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (email != null && email.isNotEmpty) 'email': email,
      if (gender != null) 'gender': gender,
      if (address != null && address.isNotEmpty) 'address': address,
      if (maritalStatus != null) 'maritalStatus': maritalStatus,
      if (department != null && department.isNotEmpty)
        'department': department,
      if (dateJoined != null && dateJoined.isNotEmpty)
        'dateJoined': dateJoined,
      'clientUuid': clientUuid,
    };

    final MemberRow row = MemberRow(
      id: clientUuid,
      fullName: fullName,
      orgUnitId: orgUnitId,
      isActive: true,
      phone: phone,
      email: email,
      gender: gender,
      address: address,
      maritalStatus: maritalStatus,
      department: department,
      dateJoined: dateJoined,
      pending: true,
    );

    await _writeCache(<MemberRow>[row, ...cached]);
    await _ref
        .read(syncRunnerProvider.notifier)
        .enqueueWrite(
          entity: 'members',
          path: '/members',
          payload: payload,
          clientUuid: clientUuid,
        );

    return MemberSaveResult(member: row, duplicatePhoneOf: duplicate?.fullName);
  }

  /// Saves an edit to a member through the sync queue, so it works with no signal.
  ///
  /// Same rule as a convert edit: the server's answer is reported, a refusal is
  /// not cached as if it had been saved, and an arriving write wins a conflict.
  Future<WriteReport> update(MemberRow member, UpdateMemberDto body) async {
    final String clientUuid = newClientUuid();
    final int? version = body.version ?? member.version;
    final WriteReport report = await _ref
        .read(syncRunnerProvider.notifier)
        .submitWrite(
          entity: 'members',
          path: '/members/${member.id}',
          payload: <String, Object?>{
            ..._memberChanges(body),
            if (version != null) 'version': version,
            'clientUuid': clientUuid,
          },
          clientUuid: clientUuid,
        );
    if (report.outcome == WriteOutcome.rejected) return report;
    await _store.open();
    final List<MemberRow> cached = await _readCache();
    await _writeCache(
      cached
          .map(
            (MemberRow m) => m.id == member.id
                ? MemberRow(
                    id: m.id,
                    fullName: body.fullName ?? m.fullName,
                    orgUnitId: body.orgUnitId ?? m.orgUnitId,
                    isActive: body.isActive ?? m.isActive,
                    phone: body.phone ?? m.phone,
                    email: body.email ?? m.email,
                    gender: body.gender ?? m.gender,
                    address: body.address ?? m.address,
                    maritalStatus: body.maritalStatus ?? m.maritalStatus,
                    department: body.department ?? m.department,
                    dateJoined: body.dateJoined ?? m.dateJoined,
                    ownerUnitName: m.ownerUnitName,
                  )
                : m,
          )
          .toList(),
    );
    return report;
  }

  /// The fields of an edit that were actually set, under the API's DTO names.
  /// An absent field is left alone by the server, so only set ones are sent.
  Map<String, Object?> _memberChanges(UpdateMemberDto body) => <String, Object?>{
    if (body.fullName != null) 'fullName': body.fullName,
    if (body.phone != null) 'phone': body.phone,
    if (body.email != null) 'email': body.email,
    if (body.gender != null) 'gender': body.gender,
    if (body.address != null) 'address': body.address,
    if (body.maritalStatus != null) 'maritalStatus': body.maritalStatus,
    if (body.department != null) 'department': body.department,
    if (body.dateJoined != null) 'dateJoined': body.dateJoined,
    if (body.orgUnitId != null) 'orgUnitId': body.orgUnitId,
    if (body.isActive != null) 'isActive': body.isActive,
  };

  /// "Deactivate" is a soft delete: the pastoral record survives, the counts
  /// drop. The spec never asks for a hard delete of a member.
  Future<WriteReport> deactivate(MemberRow member) => update(
    member,
    const UpdateMemberDto(isActive: false),
  );

  Future<ImportMembersResultModel> importCsv(String csv) async {
    final ApiResponse<ImportMembersResultModel> res = await _api
        .membersControllerImportMembers(file: csv);
    await _store.remove(_cacheKey);
    return res.data;
  }

  /// URL the app hands to the platform browser so the CSV lands in Downloads.
  String exportUrl({String? unitId}) {
    final String base = _api.baseUrl;
    return '$base/members/export/csv'
        '${unitId == null ? '' : '?unitId=$unitId'}';
  }

  String dashboardExportUrl({String format = 'xlsx', String? unitId}) {
    final String base = _api.baseUrl;
    return '$base/dashboards/export?format=$format'
        '${unitId == null ? '' : '&unitId=$unitId'}';
  }

  Future<List<MemberRow>> _readCache() async {
    final Object? raw = await _store.read(_cacheKey);
    if (raw is! List) return <MemberRow>[];
    return raw
        .map(
          (Object? e) => _fromCache(Map<String, dynamic>.from(e! as Map)),
        )
        .toList();
  }

  Future<void> _writeCache(List<MemberRow> rows) =>
      _store.write(_cacheKey, rows.map(_toCache).toList());

  Map<String, Object?> _toCache(MemberRow m) => <String, Object?>{
    'id': m.id,
    'full_name': m.fullName,
    'org_unit_id': m.orgUnitId,
    'is_active': m.isActive,
    'phone': m.phone,
    'email': m.email,
    'gender': m.gender,
    'address': m.address,
    'marital_status': m.maritalStatus,
    'department': m.department,
    'date_joined': m.dateJoined,
    'owner_unit_name': m.ownerUnitName,
    'pending': m.pending,
    'version': m.version,
  };

  MemberRow _fromCache(Map<String, dynamic> json) => MemberRow(
    id: json['id'] as String,
    fullName: json['full_name'] as String,
    orgUnitId: json['org_unit_id'] as String,
    isActive: json['is_active'] as bool? ?? true,
    phone: json['phone'] as String?,
    email: json['email'] as String?,
    gender: json['gender'] as String?,
    address: json['address'] as String?,
    maritalStatus: json['marital_status'] as String?,
    department: json['department'] as String?,
    dateJoined: json['date_joined'] as String?,
    ownerUnitName: json['owner_unit_name'] as String?,
    pending: json['pending'] as bool? ?? false,
    version: (json['version'] as num?)?.toInt(),
  );

  /// +234 801 234 5678, 08012345678 and 2348012345678 are one number.
  static String? _normalise(String? phone) {
    if (phone == null) return null;
    final String digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return null;
    if (digits.startsWith('234')) return digits;
    if (digits.startsWith('0')) return '234${digits.substring(1)}';
    return digits;
  }
}

class MemberSaveResult {
  const MemberSaveResult({required this.member, this.duplicatePhoneOf});

  final MemberRow member;

  /// Name of the member who already has this phone, when the local cache knew.
  final String? duplicatePhoneOf;

  bool get duplicateWarning => duplicatePhoneOf != null;
}

/// Search text for the register.
class MemberQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final NotifierProvider<MemberQuery, String> memberQueryProvider =
    NotifierProvider<MemberQuery, String>(MemberQuery.new);

final Provider<MembersRepository> membersRepositoryProvider =
    Provider<MembersRepository>(MembersRepository.new);

// ignore: unnecessary_underscores
final FutureProvider<List<MemberRow>> membersProvider =
    FutureProvider<List<MemberRow>>((Ref ref) async {
      final String search = ref.watch(memberQueryProvider);
      ref.watch(pendingSyncCountProvider);
      return ref
          .watch(membersRepositoryProvider)
          .list(search: search);
    });

/// Who may open the member edit form. Admin and any leader; the server then
/// checks that the member is inside the leader's subtree and refuses otherwise.
/// Soul-winners and follow-up workers do not edit the member register.
bool canEditMembers(SessionState session) =>
    session.isAdmin || session.governedLevel != null;

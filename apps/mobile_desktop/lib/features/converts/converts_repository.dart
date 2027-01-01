// ignore_for_file: use_null_aware_elements
// (the explicit `if (x != null)` reads clearer for a request body,
// and the null-aware map-entry syntax varies by analyzer version)
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../data/local_store.dart';
import '../../data/session.dart';
import '../../data/sync_providers.dart';

/// The five stages of the convert journey, in order (Master Spec Module B).
const List<String> convertStages = <String>[
  'New Convert',
  "Believers' Class",
  'Baptismal Class',
  'Baptised',
  'Planted in Parish',
];

/// A convert as the lists and forms use it.
class ConvertRow {
  const ConvertRow({
    required this.id,
    required this.fullName,
    required this.stage,
    required this.status,
    required this.ownerOrgUnitId,
    required this.decisionDate,
    required this.createdAt,
    this.phone,
    this.address,
    this.language,
    this.ownerUnitName,
    this.assignedParishId,
    this.assignedFollowupUserId,
    this.registeredByUserId,
    this.registeredByName,
    this.assignedFollowupUserName,
    this.pending = false,
    this.version,
    this.notes,
  });

  final String id;
  final String fullName;
  final String stage;
  final String status;
  final String ownerOrgUnitId;
  final DateTime decisionDate;
  final DateTime createdAt;
  final String? phone;
  final String? address;
  final String? language;
  final String? ownerUnitName;
  final String? assignedParishId;

  /// Who owns the Day 1/3/7 reminders for this decision, when the server row
  /// named one. Null on rows read before the assignment was recorded.
  final String? assignedFollowupUserId;

  /// Who added this decision — set by the server from the signed-in user at
  /// creation, never from the payload. Shown so every leader in scope can see
  /// who registered it. Null on locally-queued rows (their recorder is the
  /// signed-in user) and on rows recorded before attribution was surfaced.
  final String? registeredByUserId;
  final String? registeredByName;

  /// Who follows this decision up, by name, as the server read it.
  final String? assignedFollowupUserName;

  /// Saved on this device, not yet acknowledged by the server.
  final bool pending;

  /// Server edit version the row was read at (Phase 4.2). Echoed back on every
  /// update so the API can tell "I am overwriting a newer row" from a clean edit.
  final int? version;

  /// The worker's notes. Editable by the follow-up worker as well as the leaders.
  final String? notes;

  int get stageIndex => convertStages.indexOf(stage).clamp(0, 4);

  /// A copy with the given fields replaced. A null argument keeps the old value:
  /// the server's update works the same way (an absent field is left alone).
  ConvertRow copyWith({
    String? fullName,
    String? phone,
    String? address,
    String? language,
    String? stage,
    String? status,
    String? notes,
    String? assignedParishId,
    String? assignedFollowupUserId,
    String? assignedFollowupUserName,
    int? version,
  }) => ConvertRow(
    id: id,
    fullName: fullName ?? this.fullName,
    stage: stage ?? this.stage,
    status: status ?? this.status,
    ownerOrgUnitId: ownerOrgUnitId,
    decisionDate: decisionDate,
    createdAt: createdAt,
    phone: phone ?? this.phone,
    address: address ?? this.address,
    language: language ?? this.language,
    ownerUnitName: ownerUnitName,
    assignedParishId: assignedParishId ?? this.assignedParishId,
    assignedFollowupUserId: assignedFollowupUserId ?? this.assignedFollowupUserId,
    registeredByUserId: registeredByUserId,
    registeredByName: registeredByName,
    assignedFollowupUserName:
        assignedFollowupUserName ?? this.assignedFollowupUserName,
    pending: pending,
    version: version ?? this.version,
    notes: notes ?? this.notes,
  );

  /// The row as it will read once [changes] (the DTO's field names) are saved.
  ConvertRow withChanges(Map<String, Object?> changes) => copyWith(
    fullName: changes['fullName'] as String?,
    phone: changes['phone'] as String?,
    address: changes['address'] as String?,
    language: changes['language'] as String?,
    stage: changes['stage'] as String?,
    status: changes['status'] as String?,
    notes: changes['notes'] as String?,
    assignedParishId: changes['assignedParishId'] as String?,
    assignedFollowupUserId: changes['assignedFollowupUserId'] as String?,
  );

  factory ConvertRow.fromModel(ConvertModel m) => ConvertRow(
    id: m.id,
    fullName: m.fullName,
    stage: m.stage,
    status: m.status,
    ownerOrgUnitId: m.ownerOrgUnitId,
    decisionDate:
        DateTime.tryParse(m.decisionDate) ?? DateTime.now(),
    createdAt: DateTime.tryParse(m.createdAt) ?? DateTime.now(),
    phone: m.phone,
    address: m.address,
    language: m.language,
    ownerUnitName: m.ownerUnitName,
    assignedParishId: m.assignedParishId,
    assignedFollowupUserId: m.assignedFollowupUserId,
    registeredByUserId: m.registeredByUserId,
    registeredByName: m.registeredByName,
    assignedFollowupUserName: m.assignedFollowupUserName,
    version: m.version,
    notes: m.notes,
  );
}

/// Converts: server reads + offline-first writes.
///
/// A new convert is written to the sync queue and mirrored into the local cache
/// immediately, so the list shows it before the network answers (or at all, when
/// there is no network). The queue replays it with the same client UUID, which
/// the API treats as an idempotency key.
class ConvertsRepository {
  ConvertsRepository(this._ref);

  final Ref _ref;
  static const String _cacheKey = 'converts_cache';

  ApiClient get _api => _ref.read(apiClientProvider);
  LocalStore get _store => _ref.read(localStoreProvider);

  Future<List<ConvertRow>> list({String? search, String? stage}) async {
    await _store.open();
    List<ConvertRow> cached = await _readCache();

    try {
      final ApiResponse<ConvertPageModel> res = await _api.convertsControllerList(
        search: (search == null || search.isEmpty) ? null : search,
        stage: (stage == null || stage.isEmpty) ? null : stage,
        pageSize: 200,
      );
      final List<ConvertRow> fresh = res.data.data
          .map(ConvertRow.fromModel)
          .toList();
      // Keep not-yet-synced rows visible alongside the server's answer.
      final Set<String> serverIds = fresh.map((ConvertRow c) => c.id).toSet();
      final List<ConvertRow> pending = cached
          .where((ConvertRow c) => c.pending && !serverIds.contains(c.id))
          .toList();
      final List<ConvertRow> merged = <ConvertRow>[...pending, ...fresh];
      await _writeCache(merged.where((ConvertRow c) => !c.pending).toList());
      return _filter(merged, search, stage);
    } on ApiException catch (e) {
      if (e.statusCode == 0) {
        // Offline is a supported state, not an error: show the cache.
        return _filter(cached, search, stage);
      }
      rethrow;
    }
  }

  List<ConvertRow> _filter(
    List<ConvertRow> rows,
    String? search,
    String? stage,
  ) {
    Iterable<ConvertRow> out = rows;
    if (stage != null && stage.isNotEmpty) {
      out = out.where((ConvertRow c) => c.stage == stage);
    }
    if (search != null && search.trim().isNotEmpty) {
      final String needle = search.trim().toLowerCase();
      out = out.where(
        (ConvertRow c) =>
            c.fullName.toLowerCase().contains(needle) ||
            (c.phone ?? '').contains(needle),
      );
    }
    return out.toList()
      ..sort((ConvertRow a, ConvertRow b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Registers a convert. Always succeeds locally; the server catches up.
  Future<ConvertRow> create({
    required String fullName,
    required String ownerOrgUnitId,
    required bool consentGiven,
    String? phone,
    String? address,
    String? language,
    String? gender,
    String? ageRange,
    String? notes,
    DateTime? decisionDate,
    String? assignedParishId,
    String? assignedFollowupUserId,
  }) async {
    final String clientUuid = newClientUuid();
    final String decision =
        (decisionDate ?? DateTime.now()).toIso8601String().substring(0, 10);
    final Map<String, Object?> payload = <String, Object?>{
      'fullName': fullName,
      'ownerOrgUnitId': ownerOrgUnitId,
      'consentGiven': consentGiven,
      if (phone != null && phone.isNotEmpty) 'phone': phone,
      if (address != null && address.isNotEmpty) 'address': address,
      if (language != null) 'language': language,
      if (gender != null) 'gender': gender,
      if (ageRange != null) 'ageRange': ageRange,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
      'decisionDate': decision,
      if (assignedParishId != null) 'assignedParishId': assignedParishId,
      if (assignedFollowupUserId != null && assignedFollowupUserId.isNotEmpty)
        'assignedFollowupUserId': assignedFollowupUserId,
      'clientUuid': clientUuid,
    };

    final row = ConvertRow(
      id: clientUuid,
      fullName: fullName,
      stage: convertStages.first,
      status: 'active',
      ownerOrgUnitId: ownerOrgUnitId,
      decisionDate: DateTime.parse(decision),
      createdAt: DateTime.now(),
      phone: phone,
      address: address,
      language: language,
      assignedParishId: assignedParishId,
      assignedFollowupUserId: assignedFollowupUserId,
      pending: true,
    );

    await _store.open();
    final List<ConvertRow> cached = await _readCache();
    await _writeCache(<ConvertRow>[row, ...cached]);

    await _ref
        .read(syncRunnerProvider.notifier)
        .enqueueWrite(
          entity: 'converts',
          path: '/converts',
          payload: payload,
          clientUuid: clientUuid,
        );

    return row;
  }

  /// Advances a convert along the pipeline. The server owns stage_history, so a
  /// stage change is a PATCH with the new stage.
  /// Hand the follow-up of a decision to someone in the caller's scope. The
  /// server refuses anyone outside it (403), so the picker only offers people
  /// it has already listed as assignable.
  Future<ConvertRow> assignFollowup(String convertId, String userId) async {
    final ApiResponse<ConvertModel> res = await _api
        .convertsControllerAssignFollowup(
          id: convertId,
          body: AssignFollowupDto(userId: userId),
        );
    return ConvertRow.fromModel(res.data);
  }

  /// Saves an edit or a reassignment through the sync queue.
  ///
  /// [changes] holds only the fields that changed, under the API's DTO names
  /// (`fullName`, `assignedParishId`, …). The row's version goes with them so the
  /// server can record an overwrite. On a refusal the cached row is left as it
  /// was; otherwise the cache shows the change at once, even with no signal.
  Future<WriteReport> submitConvertChange({
    required ConvertRow convert,
    required Map<String, Object?> changes,
  }) async {
    final String clientUuid = newClientUuid();
    final Map<String, Object?> payload = <String, Object?>{
      ...changes,
      if (convert.version != null) 'version': convert.version,
      'clientUuid': clientUuid,
    };
    final WriteReport report = await _ref
        .read(syncRunnerProvider.notifier)
        .submitWrite(
          entity: 'converts',
          path: '/converts/${convert.id}',
          payload: payload,
          clientUuid: clientUuid,
        );
    if (report.outcome != WriteOutcome.rejected) {
      await _store.open();
      final List<ConvertRow> cached = await _readCache();
      await _writeCache(
        cached
            .map((ConvertRow c) => c.id == convert.id ? c.withChanges(changes) : c)
            .toList(),
      );
    }
    return report;
  }

  Future<void> changeStage(ConvertRow convert, String newStage) async {
    // `version` is the row's version when the screen drew it. Sending it is what
    // lets the server record an overwritten edit instead of silently losing it.
    await _api.convertsControllerUpdate(
      id: convert.id,
      body: UpdateConvertDto(stage: newStage, version: convert.version),
    );
  }

  Future<List<StageHistoryModel>> history(String convertId) async {
    final ApiResponse<List<StageHistoryModel>> res = await _api
        .convertsControllerHistory(id: convertId);
    return res.data;
  }

  Future<ConvertRow> get(String id) async {
    final ApiResponse<ConvertModel> res = await _api.convertsControllerGet(
      id: id,
    );
    return ConvertRow.fromModel(res.data);
  }

  Future<List<ConvertRow>> _readCache() async {
    final Object? raw = await _store.read(_cacheKey);
    if (raw is! List) return <ConvertRow>[];
    return raw
        .map(
          (Object? e) => _fromCache(Map<String, dynamic>.from(e! as Map)),
        )
        .toList();
  }

  Future<void> _writeCache(List<ConvertRow> rows) async {
    await _store.write(
      _cacheKey,
      rows.map(_toCache).toList(),
    );
  }

  Map<String, Object?> _toCache(ConvertRow c) => <String, Object?>{
    'id': c.id,
    'full_name': c.fullName,
    'stage': c.stage,
    'status': c.status,
    'owner_org_unit_id': c.ownerOrgUnitId,
    'decision_date': c.decisionDate.toIso8601String(),
    'created_at': c.createdAt.toIso8601String(),
    'phone': c.phone,
    'address': c.address,
    'language': c.language,
    'owner_unit_name': c.ownerUnitName,
    'assigned_parish_id': c.assignedParishId,
    'assigned_followup_user_id': c.assignedFollowupUserId,
    'registered_by_user_id': c.registeredByUserId,
    'registered_by_name': c.registeredByName,
    'assigned_followup_user_name': c.assignedFollowupUserName,
    'pending': c.pending,
    'version': c.version,
    'notes': c.notes,
  };

  ConvertRow _fromCache(Map<String, dynamic> json) => ConvertRow(
    id: json['id'] as String,
    fullName: json['full_name'] as String,
    stage: json['stage'] as String,
    status: json['status'] as String,
    ownerOrgUnitId: json['owner_org_unit_id'] as String,
    decisionDate:
        DateTime.tryParse(json['decision_date'] as String? ?? '') ??
        DateTime.now(),
    createdAt:
        DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
    phone: json['phone'] as String?,
    address: json['address'] as String?,
    language: json['language'] as String?,
    ownerUnitName: json['owner_unit_name'] as String?,
    assignedParishId: json['assigned_parish_id'] as String?,
    assignedFollowupUserId: json['assigned_followup_user_id'] as String?,
    registeredByUserId: json['registered_by_user_id'] as String?,
    registeredByName: json['registered_by_name'] as String?,
    assignedFollowupUserName:
        json['assigned_followup_user_name'] as String?,
    pending: json['pending'] as bool? ?? false,
    version: (json['version'] as num?)?.toInt(),
    notes: json['notes'] as String?,
  );

  /// A person's data, removed at their request (NDPR/GDPR "one-tap remove").
  Future<void> forgetLocalCopy() async {
    await _store.remove(_cacheKey);
  }
}

/// Small filter state for the list screen.
class ConvertFilter {
  const ConvertFilter({this.search = '', this.stage});
  final String search;
  final String? stage;

  ConvertFilter copyWith({String? search, String? stage, bool clearStage = false}) =>
      ConvertFilter(
        search: search ?? this.search,
        stage: clearStage ? null : (stage ?? this.stage),
      );
}

final NotifierProvider<ConvertFilterController, ConvertFilter>
convertFilterProvider =
    NotifierProvider<ConvertFilterController, ConvertFilter>(
      ConvertFilterController.new,
    );

class ConvertFilterController extends Notifier<ConvertFilter> {
  @override
  ConvertFilter build() => const ConvertFilter();

  void search(String value) => state = state.copyWith(search: value);

  void stage(String? value) =>
      state = value == null ? state.copyWith(clearStage: true) : state.copyWith(stage: value);
}

final Provider<ConvertsRepository> convertsRepositoryProvider =
    Provider<ConvertsRepository>(ConvertsRepository.new);

// ignore: unnecessary_underscores
final FutureProvider<List<ConvertRow>> convertsProvider =
    FutureProvider<List<ConvertRow>>((Ref ref) async {
      final ConvertFilter filter = ref.watch(convertFilterProvider);
      // Watching the queue depth re-reads the list after a flush, which is how a
      // pending row turns into a server row without a manual refresh.
      ref.watch(pendingSyncCountProvider);
      return ref
          .watch(convertsRepositoryProvider)
          .list(search: filter.search, stage: filter.stage);
    });

/// The ltree path of the caller's own unit, for the "nearest parish" hint.
String? ownUnitPath(Ref ref) => ref.read(sessionProvider).orgUnitPath;

/// Formats a date for the forms and lists.
///
/// Day/month/year spelled out (`07 Dec 2026`) rather than `07/12/2026`: the
/// church works across Nigeria, Ghana, Cameroon and francophone countries, and
/// `07/12` is the seventh of December in one and the twelfth of July in the
/// other. A month name cannot be misread, and it sorts the same way.
String formatDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')} ${monthAbbreviation(d.month)} ${d.year}';

/// Month names the app shows. Kept short because they sit in list rows.
const List<String> _monthAbbreviations = <String>[
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String monthAbbreviation(int month) =>
    _monthAbbreviations[(month - 1).clamp(0, 11)];

/// JSON round-trip used by the offline cache tests.
String cacheFingerprint(Object? value) => jsonEncode(value);

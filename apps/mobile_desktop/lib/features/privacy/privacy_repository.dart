import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../data/session.dart';

/// 4.3 — the data-subject side of one record.
///
/// Export and erasure are online-only on purpose: an offline "remove my data"
/// would sit in the sync queue, which is the one place a person's identifying
/// data must not linger after they asked for it to go. The sheet therefore says
/// "you need a connection" instead of pretending.
class PrivacyRepository {
  PrivacyRepository(this._api);

  final ApiClient _api;

  Future<ConsentTextModel> consentText() async {
    final ApiResponse<ConsentTextModel> res = await _api
        .privacyControllerConsentText();
    return res.data;
  }

  Future<ConsentModel> consent(String entity, String id) async {
    final ApiResponse<ConsentModel> res = await _api.privacyControllerConsent(
      entity: entity,
      id: id,
    );
    return res.data;
  }

  Future<void> withdrawConsent(
    String entity,
    String id, {
    String? note,
  }) async {
    await _api.privacyControllerRecordConsent(
      entity: entity,
      id: id,
      body: ConsentRecordDto(action: 'withdrawn', note: note),
    );
  }

  /// Everything held about the person, pretty-printed for handing over.
  Future<String> exportPerson(String entity, String id) async {
    final ApiResponse<PersonExportModel> res = await _api
        .privacyControllerExportPerson(entity: entity, id: id);
    return const JsonEncoder.withIndent('  ').convert(<String, Object?>{
      'exportedAt': res.data.exportedAt,
      'consentTextVersion': res.data.textVersion,
      'person': res.data.person,
      'consentHistory': <Object?>[
        for (final ConsentEventModel e in res.data.consent)
          <String, Object?>{
            'action': e.action,
            'textVersion': e.textVersion,
            'at': e.createdAt,
            'note': e.note,
          },
      ],
      'stageHistory': res.data.stageHistory,
      'followupTasks': res.data.followupTasks,
      'followupLogs': res.data.followupLogs,
      'memberRecord': res.data.memberRecord,
    });
  }

  Future<ErasureResultModel> erase(String entity, String id, {String? reason}) async {
    final ApiResponse<ErasureResultModel> res = await _api.privacyControllerErase(
      entity: entity,
      id: id,
      body: EraseDto(reason: reason),
    );
    return res.data;
  }

  Future<List<RetentionPolicyModel>> retention() async {
    final ApiResponse<List<RetentionPolicyModel>> res = await _api
        .privacyControllerRetention();
    return res.data;
  }
}

final Provider<PrivacyRepository> privacyRepositoryProvider =
    Provider<PrivacyRepository>(
      (Ref ref) => PrivacyRepository(ref.watch(apiClientProvider)),
    );

final FutureProvider<ConsentTextModel> consentTextProvider =
    FutureProvider<ConsentTextModel>(
      (Ref ref) => ref.watch(privacyRepositoryProvider).consentText(),
    );

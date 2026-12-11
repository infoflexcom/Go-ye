import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../data/session.dart';

/// 4.1 — the Admin's outbound message report.
///
/// Deliberately not cached or queued for offline use: spend is a live figure and
/// a stale one is worse than "you are offline".
class MessagesRepository {
  MessagesRepository(this._api);

  final ApiClient _api;

  Future<MessageUsageReportModel> usage() async {
    final ApiResponse<MessageUsageReportModel> res = await _api
        .notificationsControllerUsage();
    return res.data;
  }
}

final Provider<MessagesRepository> messagesRepositoryProvider =
    Provider<MessagesRepository>(
      (Ref ref) => MessagesRepository(ref.watch(apiClientProvider)),
    );

final FutureProvider<MessageUsageReportModel> messageUsageProvider =
    FutureProvider<MessageUsageReportModel>(
      (Ref ref) => ref.watch(messagesRepositoryProvider).usage(),
    );

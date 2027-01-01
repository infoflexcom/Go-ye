import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../data/session.dart';

/// One in-app notification, as the inbox shows it.
///
/// The server writes these when a decision is reassigned: to the new worker, and to
/// the receiving parish's pastor. Its own text is English, so the screen words the
/// title from [kind] and does not show the server's body.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.createdAt,
    this.convertId,
    this.readAt,
  });

  final String id;
  final String kind;
  final String createdAt;

  /// The decision this is about. Null for a notification that names no decision.
  final String? convertId;

  /// When the person read it. Null while it is unread.
  final String? readAt;

  bool get unread => readAt == null;

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        kind: json['kind'] as String? ?? '',
        createdAt: json['created_at'] as String? ?? '',
        convertId: json['convert_id'] as String?,
        readAt: json['read_at'] as String?,
      );
}

class NotificationsRepository {
  NotificationsRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  /// Unread first, then newest. The server sorts and limits the list.
  Future<List<AppNotification>> list() async {
    final ApiResponse<List<Map<String, dynamic>>> res =
        await _api.notificationsControllerList();
    return res.data.map(AppNotification.fromJson).toList();
  }

  Future<void> markRead(String id) async {
    await _api.notificationsControllerMarkRead(id: id);
  }
}

final Provider<NotificationsRepository> notificationsRepositoryProvider =
    Provider<NotificationsRepository>(NotificationsRepository.new);

/// The inbox. A failed read is shown as an error by the screen, not hidden.
final FutureProvider<List<AppNotification>> notificationsProvider =
    FutureProvider<List<AppNotification>>(
      (Ref ref) => ref.watch(notificationsRepositoryProvider).list(),
    );

/// How many notifications the person has not read. Zero while the inbox loads or
/// fails, so the badge never shows a number that was not read from the server.
final Provider<int> unreadCountProvider = Provider<int>((Ref ref) {
  final AsyncValue<List<AppNotification>> inbox = ref.watch(notificationsProvider);
  return inbox.when(
    data: (List<AppNotification> items) =>
        items.where((AppNotification n) => n.unread).length,
    loading: () => 0,
    error: (Object error, StackTrace stack) => 0,
  );
});

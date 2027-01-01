import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../converts/convert_detail_screen.dart';
import '../converts/converts_repository.dart';
import '../../theme/app_theme.dart';
import 'notifications_repository.dart';

/// The in-app inbox. The server's text is English, so each row's title comes from
/// its kind and the catalogue. Opening a row marks it read and opens the decision.
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  static const Key listKey = Key('notifications-list');
  static const Key emptyKey = Key('notifications-empty');
  static const Key errorKey = Key('notifications-error');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Strings strings = ref.watch(stringsProvider);
    final AsyncValue<List<AppNotification>> inbox =
        ref.watch(notificationsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(strings.get('notificationsTitle'))),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(notificationsProvider);
          await ref.read(notificationsProvider.future).catchError(
            (Object _) => <AppNotification>[],
          );
        },
        child: inbox.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (Object error, StackTrace _) => ListView(
            children: <Widget>[
              Padding(
                key: errorKey,
                padding: const EdgeInsets.all(24),
                child: Text(
                  error is ApiException
                      ? strings.errorText(error)
                      : strings.get('notificationsLoadError'),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
          data: (List<AppNotification> items) {
            if (items.isEmpty) {
              return ListView(
                children: <Widget>[
                  Padding(
                    key: emptyKey,
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      strings.get('notificationsEmpty'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              );
            }
            return ListView.separated(
              key: listKey,
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int i) =>
                  _NotificationTile(item: items[i]),
            );
          },
        ),
      ),
    );
  }
}

/// The title for a notification, by kind. Unknown kinds get a neutral line rather
/// than the server's English body, which is not translated.
String notificationTitle(Strings strings, AppNotification n) {
  switch (n.kind) {
    case 'followup_assigned':
      return strings.get('notifReassignedToYou');
    case 'parish_received':
      return strings.get('notifReassignedToParish');
    default:
      return strings.get('notifOther');
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({required this.item});

  final AppNotification item;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final NotificationsRepository repo =
        ref.read(notificationsRepositoryProvider);
    final String? convertId = item.convertId;
    if (item.unread) {
      await repo.markRead(item.id).catchError((Object _) {});
      ref.invalidate(notificationsProvider);
    }
    if (convertId == null || !context.mounted) return;
    final ConvertRow row =
        await ref.read(convertsRepositoryProvider).get(convertId);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => ConvertDetailScreen(convert: row),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Strings strings = ref.watch(stringsProvider);
    final bool unread = item.unread;
    return Card(
      elevation: 0,
      color: unread ? GoYeColors.green.withValues(alpha: 0.08) : null,
      child: ListTile(
        leading: Icon(
          unread ? Icons.mark_email_unread_outlined : Icons.drafts_outlined,
          color: unread ? GoYeColors.green : GoYeColors.textMuted,
        ),
        title: Text(
          notificationTitle(strings, item),
          style: TextStyle(
            fontWeight: unread ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        subtitle: Text(item.createdAt),
        trailing: unread
            ? TextButton(
                onPressed: () async {
                  await ref
                      .read(notificationsRepositoryProvider)
                      .markRead(item.id)
                      .catchError((Object _) {});
                  ref.invalidate(notificationsProvider);
                },
                child: Text(strings.get('markRead')),
              )
            : null,
        onTap: item.convertId == null ? null : () => _open(context, ref),
      ),
    );
  }
}

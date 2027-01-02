import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/language.dart';
import '../../data/sync_providers.dart';
import '../../data/sync_queue.dart';
import '../../theme/app_theme.dart';

/// Offline/queue indicator: always visible, because a field worker must know
/// whether the record they just saved has reached the server.
class SyncBadge extends ConsumerWidget {
  const SyncBadge({super.key, this.onDark = false});

  static const Key badgeKey = Key('sync-badge');

  final bool onDark;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<SyncOutcome> last = ref.watch(lastSyncProvider);
    final int pending = ref.watch(pendingSyncCountProvider);
    final bool offline = ref.watch(offlineProvider);

    final Color color;
    final IconData icon;
    final String label;
    if (offline) {
      color = GoYeColors.red;
      icon = Icons.cloud_off;
      label = pending == 0
          ? context.strings.get('offlineShort')
          : '${context.strings.get('offlineShort')} · '
                '${context.strings.get('pendingSync', <String, Object?>{'count': pending})}';
    } else if (pending > 0) {
      color = const Color(0xFFB26A00);
      icon = Icons.sync;
      // Mid-run the queue is often non-empty while it drains; saying "syncing"
      // then is true, where "N to sync" reads like the run is stuck.
      final bool running = last.isLoading;
      label = running
          ? context.strings.get('syncing', <String, Object?>{'count': pending})
          : context.strings.get('pendingSync', <String, Object?>{'count': pending});
    } else {
      color = GoYeColors.green;
      icon = Icons.cloud_done;
      label = context.strings.get('synced');
    }

    final Color textColor = onDark ? GoYeColors.white : color;
    return Tooltip(
      message: last.maybeWhen(
        data: (SyncOutcome outcome) => describeOutcome(
          outcome,
          strings: context.strings,
        ),
        orElse: () => context.strings.get('savedOnDevice'),
      ),
      child: Container(
        key: badgeKey,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: onDark ? 0.22 : 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: onDark ? GoYeColors.white : color),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

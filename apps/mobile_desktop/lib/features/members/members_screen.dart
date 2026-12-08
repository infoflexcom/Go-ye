import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/ui_states.dart';
import '../../data/session.dart';
import '../../data/sync_providers.dart';
import '../../theme/app_theme.dart';
import '../shell/sync_badge.dart';
import 'member_form_sheet.dart';
import 'member_import_sheet.dart';
import '../privacy/privacy_sheet.dart';
import 'members_repository.dart';

/// 3.3 — the member register.
///
/// Every unit keeps its own roll, and the totals shown at the top are the same
/// numbers the dashboards roll up: own members and members including everything
/// below. The list itself is already RLS-limited, so a parish pastor never sees
/// the zone's roll.
class MembersScreen extends ConsumerStatefulWidget {
  const MembersScreen({super.key});

  static const Key addButtonKey = Key('members-add');
  static const Key searchFieldKey = Key('members-search');
  static const Key listKey = Key('members-list');
  static const Key importButtonKey = Key('members-import');
  static const Key exportButtonKey = Key('members-export');

  @override
  ConsumerState<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends ConsumerState<MembersScreen> {
  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final AsyncValue<List<MemberRow>> members = ref.watch(membersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Members'),
        actions: <Widget>[
          IconButton(
            key: MembersScreen.importButtonKey,
            tooltip: 'Import from CSV',
            onPressed: () => showModalBottomSheet<bool>(
              context: context,
              isScrollControlled: true,
              builder: (BuildContext context) => const MemberImportSheet(),
            ).then((bool? done) {
              if (done == true) ref.invalidate(membersProvider);
            }),
            icon: const Icon(Icons.upload_file_outlined),
          ),
          IconButton(
            key: MembersScreen.exportButtonKey,
            tooltip: 'Export my register as CSV',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (BuildContext context) => _ExportSheet(
                url: ref.read(membersRepositoryProvider).exportUrl(),
              ),
            ),
            icon: const Icon(Icons.download_outlined),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Center(child: SyncBadge()),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: TextField(
              key: MembersScreen.searchFieldKey,
              onChanged: (String v) =>
                  ref.read(memberQueryProvider.notifier).set(v),
              decoration: InputDecoration(
                hintText: 'Search name, phone or department',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                filled: true,
                fillColor: GoYeColors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: MembersScreen.addButtonKey,
        onPressed: () => showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          builder: (BuildContext context) => const MemberFormSheet(),
        ).then((bool? saved) {
          if (saved == true) ref.invalidate(membersProvider);
        }),
        icon: const Icon(Icons.person_add_alt),
        label: const Text('Add member'),
      ),
      body: members.when(
        loading: () => const LoadingState(message: 'Loading the register…'),
        error: (Object e, StackTrace _) => ErrorState(
          message: e is ApiException ? e.message : 'Could not load members.',
          onRetry: () => ref.invalidate(membersProvider),
        ),
        data: (List<MemberRow> rows) {
          if (rows.isEmpty) {
            return EmptyState(
              title: 'No members yet',
              message: session.isAdmin
                  ? 'Members added by any unit appear here.'
                  : 'Add the first member of your unit, or import a CSV from Excel.',
              icon: Icons.groups_outlined,
              action: FilledButton.icon(
                onPressed: () => showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  builder: (BuildContext context) => const MemberFormSheet(),
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add a member'),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              await ref.read(syncRunnerProvider.notifier).flush();
              ref.invalidate(membersProvider);
            },
            child: ListView.separated(
              key: MembersScreen.listKey,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int i) =>
                  _MemberCard(row: rows[i]),
            ),
          );
        },
      ),
    );
  }
}

class _MemberCard extends ConsumerWidget {
  const _MemberCard({required this.row});

  final MemberRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: row.pending
              ? const Color(0xFFB26A00).withValues(alpha: 0.5)
              : const Color(0xFFE3E6EB),
        ),
      ),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: CircleAvatar(
          backgroundColor: row.isActive
              ? GoYeColors.green.withValues(alpha: 0.12)
              : GoYeColors.textMuted.withValues(alpha: 0.12),
          child: Text(
            row.fullName.isEmpty ? '?' : row.fullName[0].toUpperCase(),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: row.isActive ? GoYeColors.green : GoYeColors.textMuted,
            ),
          ),
        ),
        title: Text(row.fullName),
        subtitle: Text(
          [
            if (row.phone != null) row.phone!,
            if (row.department != null) row.department!,
            if (row.ownerUnitName != null) row.ownerUnitName!,
          ].join(' · '),
          style: const TextStyle(fontSize: 12.5),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (row.pending)
              const StatusChip(
                label: 'to sync',
                color: Color(0xFFB26A00),
                icon: Icons.sync,
              )
            else if (!row.isActive)
              const StatusChip(
                label: 'inactive',
                color: GoYeColors.textMuted,
              ),
            PopupMenuButton<String>(
              tooltip: 'Member actions',
              onSelected: (String action) async {
                if (action == 'privacy') {
                  // Members hold the same personal data as converts, so the same
                  // three rights must be reachable from the member register.
                  await showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    builder: (BuildContext context) => PrivacySheet(
                      entity: 'members',
                      id: row.id,
                      name: row.fullName,
                    ),
                  );
                  return;
                }
                if (action == 'deactivate') {
                  final bool? ok = await showDialog<bool>(
                    context: context,
                    builder: (BuildContext context) => AlertDialog(
                      title: const Text('Deactivate this member?'),
                      content: Text(
                        '${row.fullName} leaves the active roll but the record '
                        'stays, so totals can be audited later.',
                      ),
                      actions: <Widget>[
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: const Text('Deactivate'),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await ref
                        .read(membersRepositoryProvider)
                        .deactivate(row);
                    ref.invalidate(membersProvider);
                  }
                }
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'deactivate',
                  child: Text('Deactivate'),
                ),
                const PopupMenuItem<String>(
                  value: 'privacy',
                  child: Text('Privacy & data'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ExportSheet extends StatelessWidget {
  const _ExportSheet({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Export the register', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'The download opens in your browser, so the file lands in your '
            'Downloads folder. Only the rows you may see are exported.',
          ),
          const SizedBox(height: 12),
          SelectableText(
            url,
            style: const TextStyle(fontSize: 12, color: GoYeColors.textMuted),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

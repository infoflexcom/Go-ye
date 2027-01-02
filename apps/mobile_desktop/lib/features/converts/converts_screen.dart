import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../data/session.dart';
import '../../data/sync_providers.dart';
import '../../theme/app_theme.dart';
import '../shell/sync_badge.dart';
import 'convert_detail_screen.dart';
import 'convert_form_sheet.dart';
import 'converts_repository.dart';

/// 3.2 — the convert list.
///
/// Search and stage filters run over whatever the caller may see (RLS decides
/// that), and pending offline rows are shown with a badge rather than hidden:
/// a soul-winner who just registered somebody must see them in the list.
class ConvertsScreen extends ConsumerWidget {
  const ConvertsScreen({super.key});

  static const Key addButtonKey = Key('converts-add');
  static const Key searchFieldKey = Key('converts-search');
  static const Key listKey = Key('converts-list');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    final ConvertFilter filter = ref.watch(convertFilterProvider);
    final AsyncValue<List<ConvertRow>> converts = ref.watch(convertsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.get('converts')),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Center(child: SyncBadge()),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(104),
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: TextField(
                  key: ConvertsScreen.searchFieldKey,
                  onChanged: (String v) =>
                      ref.read(convertFilterProvider.notifier).search(v),
                  decoration: InputDecoration(
                    hintText: context.strings.get('searchConverts'),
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
              SizedBox(
                height: 40,
                // All six stage chips are built, even off-screen: a lazy
                // horizontal ListView only materialises what fits the viewport,
                // which hides the later stages from both the user (no scroll
                // affordance) and a widget test.
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: <Widget>[
                      ChoiceChip(
                        label: Text(context.strings.get('allStages')),
                        selected: filter.stage == null,
                        onSelected: (_) =>
                            ref.read(convertFilterProvider.notifier).stage(null),
                      ),
                      for (final String stage in convertStages) ...<Widget>[
                        const SizedBox(width: 8),
                        ChoiceChip(
                          label: Text(stage),
                          selected: filter.stage == stage,
                          onSelected: (_) => ref
                              .read(convertFilterProvider.notifier)
                              .stage(stage),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: ConvertsScreen.addButtonKey,
        onPressed: () => showModalBottomSheet<bool>(
          context: context,
          isScrollControlled: true,
          builder: (BuildContext context) => const ConvertFormSheet(),
        ).then((bool? saved) {
          if (saved == true) ref.invalidate(convertsProvider);
        }),
        icon: const Icon(Icons.person_add_alt_1),
        label: Text(context.strings.get('newDecision')),
      ),
      body: converts.when(
        loading: () =>
            LoadingState(message: context.strings.get('loadingConverts')),
        error: (Object e, StackTrace _) => ErrorState(
          message: e is ApiException
              ? context.strings.errorText(e)
              : context.strings.get('couldNotLoadConverts'),
          onRetry: () => ref.invalidate(convertsProvider),
        ),
        data: (List<ConvertRow> rows) {
          if (rows.isEmpty) {
            return EmptyState(
              title: filter.search.isEmpty && filter.stage == null
                  ? context.strings.get('noConvertsYet')
                  : context.strings.get('nothingMatchesFilter'),
              message: session.isAdmin
                  ? context.strings.get('convertsAppear')
                  : context.strings.get('registerFirstDecision'),
              icon: Icons.volunteer_activism_outlined,
              action: FilledButton.icon(
                onPressed: () => showModalBottomSheet<bool>(
                  context: context,
                  isScrollControlled: true,
                  builder: (BuildContext context) => const ConvertFormSheet(),
                ),
                icon: const Icon(Icons.add),
                label: Text(context.strings.get('addDecision')),
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: () async {
              await ref.read(syncRunnerProvider.notifier).flush();
              ref.invalidate(convertsProvider);
            },
            child: ListView.separated(
              key: ConvertsScreen.listKey,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
              itemCount: rows.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (BuildContext context, int i) =>
                  _ConvertCard(row: rows[i]),
            ),
          );
        },
      ),
    );
  }
}

class _ConvertCard extends ConsumerWidget {
  const _ConvertCard({required this.row});

  final ConvertRow row;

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
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (BuildContext context) =>
                ConvertDetailScreen(convert: row),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  CircleAvatar(
                    backgroundColor: GoYeColors.navy.withValues(alpha: 0.10),
                    child: Text(
                      row.fullName.isEmpty
                          ? '?'
                          : row.fullName[0].toUpperCase(),
                      style: const TextStyle(
                        color: GoYeColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          row.fullName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          [
                            if (row.phone != null) row.phone!,
                            if (row.ownerUnitName != null) row.ownerUnitName!,
                            if (row.registeredByName != null)
                              '${context.strings.get('addedBy')}: ${row.registeredByName}',
                            formatDate(row.decisionDate),
                          ].join(' · '),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: GoYeColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (row.pending)
                    const StatusChip(
                      label: 'to sync',
                      color: Color(0xFFB26A00),
                      icon: Icons.sync,
                    )
                  else
                    StatusChip(
                      label: row.stage,
                      color: stageColor(row.stage),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              _StageTrack(stage: row.stage),
            ],
          ),
        ),
      ),
    );
  }
}

/// The five-dot pipeline, so a glance shows how far someone has travelled.
class _StageTrack extends StatelessWidget {
  const _StageTrack({required this.stage});

  final String stage;

  @override
  Widget build(BuildContext context) {
    final int index = convertStages.indexOf(stage);
    return Row(
      children: <Widget>[
        for (int i = 0; i < convertStages.length; i++) ...<Widget>[
          Expanded(
            child: Container(
              height: 5,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: i <= index
                    ? stageColor(stage)
                    : const Color(0xFFE3E6EB),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

Color stageColor(String stage) => switch (stage) {
  'New Convert' => GoYeColors.red,
  "Believers' Class" => const Color(0xFFB26A00),
  'Baptismal Class' => GoYeColors.navy,
  'Baptised' => GoYeColors.navyLight,
  _ => GoYeColors.green,
};

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/ui_states.dart';
import '../../data/dashboard_repository.dart';
import '../../theme/app_theme.dart';
import '../converts/converts_repository.dart';
import '../converts/converts_screen.dart';
import '../members/members_screen.dart';
import 'dashboard_screen.dart';
import 'kpi_widgets.dart';

/// One unit's dashboard, reached by tapping it in the table above.
///
/// Identical KPIs and the same drill-down table, one level down. The stack of
/// these screens *is* the drill-down path Admin takes from Global > Country >
/// Region > … > Parish, and a leader starts at their own level.
class DrilldownScreen extends ConsumerWidget {
  const DrilldownScreen({super.key, required this.unit});

  final UnitTotal unit;

  static const Key kpisKey = Key('drilldown-kpis');
  static const Key tableKey = Key('drilldown-table');
  static const Key backToTopKey = Key('drilldown-pop-to-top');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<DashboardData> data = ref.watch(
      unitDashboardProvider(unit.id),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(unit.name),
        leading: BackButton(
          key: DrilldownScreen.backToTopKey,
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Export this unit and everything below it',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (BuildContext context) => ExportSheet(unitId: unit.id),
            ),
            icon: const Icon(Icons.file_download_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusChip(label: unit.level, color: GoYeColors.navy),
              const SizedBox(width: 8),
              StatusChip(
                label: '${unit.totalConverts} converts below',
                color: GoYeColors.green,
              ),
            ],
          ),
          const SizedBox(height: 12),
          data.when(
            loading: () => const SizedBox(
              height: 180,
              child: LoadingState(message: 'Counting…'),
            ),
            error: (Object e, StackTrace _) => ErrorState(
              message: e is ApiException ? e.message : 'Could not load this unit.',
              onRetry: () => ref.invalidate(unitDashboardProvider(unit.id)),
            ),
            data: (DashboardData d) => Column(
              key: DrilldownScreen.kpisKey,
              children: <Widget>[
                KpiGrid(
                  tiles: <Widget>[
                    KpiTile(
                      label: 'Converts (own)',
                      value: d.directConverts,
                      color: GoYeColors.navy,
                      icon: Icons.person_add_alt_1_outlined,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              const ConvertsScreen(),
                        ),
                      ),
                    ),
                    KpiTile(
                      label: 'Converts (with below)',
                      value: d.totalConverts,
                      color: GoYeColors.green,
                      icon: Icons.account_tree_outlined,
                    ),
                    KpiTile(
                      label: 'Members (own)',
                      value: d.directMembers,
                      color: GoYeColors.navy,
                      icon: Icons.groups_outlined,
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (BuildContext context) =>
                              const MembersScreen(),
                        ),
                      ),
                    ),
                    KpiTile(
                      label: 'Members (with below)',
                      value: d.totalMembers,
                      color: GoYeColors.green,
                      icon: Icons.diversity_3_outlined,
                    ),
                    KpiTile(
                      label: 'Contacted < 24 h',
                      value: d.contactedWithin24h,
                      suffix: '%',
                      color: GoYeColors.navyLight,
                      icon: Icons.schedule,
                    ),
                    KpiTile(
                      label: 'Follow-up completion',
                      value: d.followupCompletionRate,
                      suffix: '%',
                      color: GoYeColors.navyLight,
                      icon: Icons.task_alt,
                    ),
                    KpiTile(
                      label: 'Baptised',
                      value: d.baptisedPct,
                      suffix: '%',
                      color: GoYeColors.green,
                      icon: Icons.water_drop_outlined,
                    ),
                    KpiTile(
                      label: 'Neglected',
                      value: d.neglectedConverts,
                      color: d.neglectedConverts > 0
                          ? GoYeColors.red
                          : GoYeColors.green,
                      icon: Icons.person_off_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFFE3E6EB)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'The convert journey',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        for (final String stage in convertStages)
                          StageBar(
                            label: stage,
                            value: d.stageCount(stage),
                            max: d.byStage.fold<int>(
                              0,
                              (int m, StageCount s) => s.count > m ? s.count : m,
                            ),
                            color: stageColor(stage),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          DrilldownTable(
            key: DrilldownScreen.tableKey,
            unitId: unit.id,
            level: unit.level,
          ),
        ],
      ),
    );
  }
}

/// One unit's KPIs. A family so each drill-down keeps its own cache.
// ignore: unnecessary_underscores
final FutureProviderFamily<DashboardData, String> unitDashboardProvider =
    FutureProvider.family<DashboardData, String>((
      Ref ref,
      String unitId,
    ) async {
      return ref.watch(dashboardRepositoryProvider).forUnit(unitId);
    });

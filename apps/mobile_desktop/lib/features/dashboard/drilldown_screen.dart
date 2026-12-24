import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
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
            tooltip: context.strings.get('exportThisUnitAndBelow'),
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
                label: context.strings.get(
                  'convertsBelow',
                  <String, Object?>{'count': unit.totalConverts},
                ),
                color: GoYeColors.green,
              ),
            ],
          ),
          const SizedBox(height: 12),
          data.when(
            loading: () => SizedBox(
              height: 180,
              child: LoadingState(message: context.strings.get('counting')),
            ),
            error: (Object e, StackTrace _) => ErrorState(
              message: e is ApiException
                  ? context.strings.errorText(e)
                  : context.strings.get('couldNotLoadUnit'),
              onRetry: () => ref.invalidate(unitDashboardProvider(unit.id)),
            ),
            data: (DashboardData d) => Column(
              key: DrilldownScreen.kpisKey,
              children: <Widget>[
                KpiGrid(
                  tiles: <Widget>[
                    KpiTile(
                      label: context.strings.get('convertsOwn'),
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
                      label: context.strings.get('convertsWithBelow'),
                      value: d.totalConverts,
                      color: GoYeColors.green,
                      icon: Icons.account_tree_outlined,
                    ),
                    KpiTile(
                      label: context.strings.get('membersOwn'),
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
                      label: context.strings.get('membersWithBelow'),
                      value: d.totalMembers,
                      color: GoYeColors.green,
                      icon: Icons.diversity_3_outlined,
                    ),
                    KpiTile(
                      label: context.strings.get('contacted24h'),
                      value: d.contactedWithin24h,
                      suffix: '%',
                      color: GoYeColors.navyLight,
                      icon: Icons.schedule,
                    ),
                    KpiTile(
                      label: context.strings.get('followupCompletion'),
                      value: d.followupCompletionRate,
                      suffix: '%',
                      color: GoYeColors.navyLight,
                      icon: Icons.task_alt,
                    ),
                    KpiTile(
                      label: context.strings.get('baptised'),
                      value: d.baptisedPct,
                      suffix: '%',
                      color: GoYeColors.green,
                      icon: Icons.water_drop_outlined,
                    ),
                    KpiTile(
                      label: context.strings.get('neglected'),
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
                          context.strings.get('convertJourney'),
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
final unitDashboardProvider =
    FutureProvider.family<DashboardData, String>((
      Ref ref,
      String unitId,
    ) async {
      return ref.watch(dashboardRepositoryProvider).forUnit(unitId);
    });

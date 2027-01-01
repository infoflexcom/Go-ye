import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:goye_api/goye_api.dart';

import '../../app_strings.dart';
import '../../router/app_router.dart';
import '../notifications/notifications_repository.dart';
import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../data/dashboard_repository.dart';
import '../../data/export_files.dart';
import '../../data/session.dart';
import '../../data/sync_providers.dart';
import '../../theme/app_theme.dart';
import '../converts/converts_repository.dart';
import '../converts/converts_screen.dart';
import '../shell/sync_badge.dart';
import 'drilldown_screen.dart';
import 'kpi_widgets.dart';

/// 3.4 — the roll-up dashboard.
///
/// Admin lands on the global view (countries, comparison table, grand total);
/// a leader lands on their own unit with own + including-below totals and the
/// same tiles. Tapping a child unit opens the same screen one level down, so
/// every number is reachable to the parish without a second UI.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const Key scopeCardKey = Key('dashboard-scope');
  static const Key statsRowKey = Key('dashboard-stats');
  static const Key funnelKey = Key('dashboard-funnel');
  static const Key exportKey = Key('dashboard-export');
  static const Key drillKey = Key('dashboard-drill');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    final Strings strings = ref.watch(stringsProvider);
    final AsyncValue<DashboardData> dashboard = ref.watch(myDashboardProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.get('dashboard')),
        actions: <Widget>[
          IconButton(
            key: const Key('dashboard-notifications'),
            tooltip: strings.get('notificationsTitle'),
            onPressed: () => context.push(GoYeRoutes.notificationsPath),
            icon: Badge.count(
              count: ref.watch(unreadCountProvider),
              isLabelVisible: ref.watch(unreadCountProvider) > 0,
              child: const Icon(Icons.notifications_outlined),
            ),
          ),
          IconButton(
            key: DashboardScreen.exportKey,
            tooltip: strings.get('exportCsvOrExcel'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              builder: (BuildContext context) => const ExportSheet(),
            ),
            icon: const Icon(Icons.file_download_outlined),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Center(child: SyncBadge()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(syncRunnerProvider.notifier).flush();
          ref.invalidate(myDashboardProvider);
        },
        // A SingleChildScrollView, not a ListView: this page is a fixed set of
        // sections, and a lazy list would leave the KPI tiles below the fold
        // unbuilt — invisible to a screen reader's traversal and to a widget
        // test that verifies every KPI has a tile.
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _ScopeCard(session: session, key: DashboardScreen.scopeCardKey),
              const SizedBox(height: 14),
              dashboard.when(
                loading: () => SizedBox(
                  height: 180,
                  child: LoadingState(
                    message: context.strings.get('counting'),
                  ),
                ),
                error: (Object error, StackTrace _) => ErrorState(
                  message: error is ApiException
                      ? error.message
                      : context.strings.get('couldNotLoadDashboard'),
                  onRetry: () => ref.invalidate(myDashboardProvider),
                ),
                data: (DashboardData data) => _DashboardBody(data: data),
              ),
              const SizedBox(height: 18),
              if (session.isAdmin) const _AdminBanner(),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  '${GoYeStrings.appName} · ${GoYeStrings.builtBy}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: GoYeColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashboardBody extends ConsumerWidget {
  const _DashboardBody({required this.data});

  final DashboardData data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int maxStage = data.byStage.fold<int>(
      0,
      (int m, StageCount s) => s.count > m ? s.count : m,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          data.name,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(
          context.strings.get('ownAndBelow', <String, Object?>{
            'level': data.level,
          }),
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 12),
        KpiGrid(
          key: DashboardScreen.statsRowKey,
          tiles: <Widget>[
            KpiTile(
              label: context.strings.get('convertsOwn'),
              value: data.directConverts,
              color: GoYeColors.navy,
              icon: Icons.person_add_alt_1_outlined,
              note: context.strings.get('noteRegisteredHere'),
            ),
            KpiTile(
              label: context.strings.get('convertsWithBelow'),
              value: data.totalConverts,
              color: GoYeColors.green,
              icon: Icons.account_tree_outlined,
              note: context.strings.get('noteUnitAndBelow'),
              onTap: () => _openConverts(context, ref, null),
            ),
            KpiTile(
              label: context.strings.get('membersOwn'),
              value: data.directMembers,
              color: GoYeColors.navy,
              icon: Icons.groups_outlined,
              note: context.strings.get('noteOnRegister'),
            ),
            KpiTile(
              label: context.strings.get('membersWithBelow'),
              value: data.totalMembers,
              color: GoYeColors.green,
              icon: Icons.diversity_3_outlined,
              note: context.strings.get('noteRolledUp'),
            ),
            KpiTile(
              label: context.strings.get('newThisWeek'),
              value: data.newThisWeek,
              color: GoYeColors.red,
              icon: Icons.fiber_new_outlined,
            ),
            KpiTile(
              label: context.strings.get('newThisMonth'),
              value: data.newThisMonth,
              color: GoYeColors.red,
              icon: Icons.calendar_month_outlined,
            ),
            KpiTile(
              label: context.strings.get('contacted24h'),
              value: data.contactedWithin24h,
              suffix: '%',
              color: GoYeColors.navyLight,
              icon: Icons.schedule,
              note: context.strings.get('day1OnTime'),
            ),
            KpiTile(
              label: context.strings.get('followupCompletion'),
              value: data.followupCompletionRate,
              suffix: '%',
              color: GoYeColors.navyLight,
              icon: Icons.task_alt,
              note: context.strings.get('noteRemindersOnTime'),
            ),
            KpiTile(
              label: context.strings.get('baptised'),
              value: data.baptisedPct,
              suffix: '%',
              color: GoYeColors.green,
              icon: Icons.water_drop_outlined,
              note: context.strings.get('noteShareOfConverts'),
            ),
            KpiTile(
              label: context.strings.get('planted'),
              value: data.plantedPct,
              suffix: '%',
              color: GoYeColors.green,
              icon: Icons.church_outlined,
              note: context.strings.get('noteSettledInParish'),
            ),
            KpiTile(
              label: context.strings.get('neglected'),
              value: data.neglectedConverts,
              color: data.neglectedConverts > 0
                  ? GoYeColors.red
                  : GoYeColors.green,
              icon: Icons.person_off_outlined,
              note: context.strings.get('noteNoContact7'),
            ),
            KpiTile(
              label: context.strings.get('tractsShared'),
              value: data.tractsShared,
              color: GoYeColors.navy,
              icon: Icons.share_outlined,
            ),
          ],
        ),
        const SizedBox(height: 18),
        Card(
          key: DashboardScreen.funnelKey,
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
                    value: data.stageCount(stage),
                    max: maxStage,
                    color: stageColor(stage),
                  ),
                const SizedBox(height: 4),
                Text(
                  context.strings.get('tapStageToList'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: GoYeColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        DrilldownTable(
          unitId: data.unitId,
          level: data.level,
          // No unitId means the API answered for the caller (Admin: the whole
          // church, whose children are countries). That is a real scope even
          // though it has no row of its own.
          scopeId: data.unitId.isEmpty ? null : data.unitId,
        ),
      ],
    );
  }

  void _openConverts(BuildContext context, WidgetRef ref, String? stage) {
    ref.read(convertFilterProvider.notifier).stage(stage);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const ConvertsScreen(),
      ),
    );
  }
}

/// The comparison table: one row per child unit, with totals. This is the
/// "country comparison table" for Admin and the "zone table" for a province —
/// the same widget, because the API answers the same shape at every level.
class DrilldownTable extends ConsumerWidget {
  const DrilldownTable({
    super.key,
    required this.unitId,
    required this.level,
    this.scopeId,
  });

  /// The scope the API answered for, used for the child request. Empty on a
  /// global dashboard (Admin without a unit), so [scopeId] is null there.
  final String unitId;
  final String level;

  /// The unit whose children to list, or null for "everything below me".
  final String? scopeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<List<UnitTotal>> children = ref.watch(
      unitChildrenProvider(scopeId),
    );
    final AsyncValue<List<UnitTotal>> descendants = ref.watch(
      unitDescendantsProvider(scopeId),
    );
    return children.when(
      loading: () => Padding(
        padding: const EdgeInsets.all(24),
        child: LoadingState(
          message: context.strings.get('loadingLevelsBelow'),
        ),
      ),
      error: (Object e, StackTrace _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          e is ApiException
              ? context.strings.errorText(e)
              : context.strings.get('couldNotLoadChildUnits'),
          style: const TextStyle(color: GoYeColors.red),
        ),
      ),
      data: (List<UnitTotal> allRows) {
        if (allRows.isEmpty) return const SizedBox.shrink();
        // The API adds one row for the unit being drilled into when that unit
        // registered records itself. It is not a child: counting it as one made
        // the "total" line double-count, and letting it be tapped opened the
        // same unit again. Split it out and show it as what it is.
        final List<UnitTotal> selfRows = allRows
            .where((UnitTotal r) => r.isSelf)
            .toList();
        final List<UnitTotal> rows = allRows
            .where((UnitTotal r) => !r.isSelf)
            .toList();
        final int totalConverts = rows.fold<int>(
          0,
          (int s, UnitTotal r) => s + r.totalConverts,
        );
        final int totalMembers = rows.fold<int>(
          0,
          (int s, UnitTotal r) => s + r.totalMembers,
        );
        final Widget primary = Card(
          key: DashboardScreen.drillKey,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Color(0xFFE3E6EB)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The hint used to sit beside the title unbounded, so at 2x text
                // the pair was wider than a phone. It wraps under the title
                // instead — same words, still visible, no overflow.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 2,
                  children: <Widget>[
                    Text(
                      context.strings.get('levelsBelow'),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      context.strings.get('tapToDrillDown'),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (selfRows.isNotEmpty)
                  _row(
                    context,
                    name: context.strings.get('registeredHere'),
                    level: selfRows.first.level,
                    converts: selfRows.first.totalConverts,
                    members: selfRows.first.totalMembers,
                    direct: selfRows.first.directConverts,
                  ),
                _row(
                  context,
                  // With an own row shown, this line is the children's sum and
                  // must say so; "Total" would read as including the row above.
                  name: selfRows.isEmpty
                      ? context.strings.get('total')
                      : context.strings.get('totalOfLevelsBelow'),
                  level: '${rows.length} ${_childLabel(level, context.strings)}',
                  converts: totalConverts,
                  members: totalMembers,
                  bold: true,
                ),
                const Divider(height: 12),
                for (final UnitTotal row in rows)
                  InkWell(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            DrilldownScreen(unit: row),
                      ),
                    ),
                    child: _row(
                      context,
                      name: row.name,
                      level: row.level,
                      converts: row.totalConverts,
                      members: row.totalMembers,
                      direct: row.directConverts,
                    ),
                  ),
              ],
            ),
          ),
        );
        // Below the direct-children table, every deeper level in the subtree:
        // a country sees provinces/zones/areas/parishes under its regions, a
        // region sees zones/areas/parishes under its provinces, a zone sees
        // parishes under its areas. Direct children are already listed above,
        // so their level is filtered out rather than printed twice.
        final Set<String> directLevels = rows
            .map((UnitTotal r) => r.level)
            .toSet();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            primary,
            _deeperSection(context, descendants, directLevels),
          ],
        );
      },
    );
  }

  /// The deeper-than-direct levels below this unit, grouped by level.
  ///
  /// Country → Provinces, Zones, Areas, Parishes (Regions are the direct
  /// table above); Region → Zones, Areas, Parishes; Zone → Parishes;
  /// Area → nothing extra (Parishes are its direct table). Each row is a
  /// drill-down target, exactly like a direct child.
  Widget _deeperSection(
    BuildContext context,
    AsyncValue<List<UnitTotal>> descendants,
    Set<String> directLevels,
  ) {
    return descendants.when(
      loading: () => const SizedBox.shrink(),
      error: (Object e, StackTrace _) => Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          e is ApiException
              ? context.strings.errorText(e)
              : context.strings.get('couldNotLoadChildUnits'),
          style: const TextStyle(color: GoYeColors.red),
        ),
      ),
      data: (List<UnitTotal> all) {
        final List<UnitTotal> deeper = all
            .where(
              (UnitTotal r) => !r.isSelf && !directLevels.contains(r.level),
            )
            .toList();
        if (deeper.isEmpty) return const SizedBox.shrink();
        const List<String> order = <String>[
          'country',
          'region',
          'province',
          'zone',
          'area',
          'parish',
        ];
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFE3E6EB)),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.strings.get('deeperLevelsBelow'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  for (final String lvl in order)
                    if (deeper.any((UnitTotal r) => r.level == lvl)) ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 2),
                        child: Text(
                          '${deeper.where((UnitTotal r) => r.level == lvl).length} ${_levelLabel(lvl, context.strings)}',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      for (final UnitTotal row in deeper.where(
                        (UnitTotal r) => r.level == lvl,
                      ))
                        InkWell(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (BuildContext context) =>
                                  DrilldownScreen(unit: row),
                            ),
                          ),
                          child: _row(
                            context,
                            name: row.name,
                            level: row.level,
                            converts: row.totalConverts,
                            members: row.totalMembers,
                            direct: row.directConverts,
                          ),
                        ),
                    ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// The plural a level itself is called, in the reader's language.
  static String _levelLabel(String level, Strings strings) => strings.get(
    switch (level) {
      'country' => 'levelCountries',
      'region' => 'levelRegions',
      'province' => 'levelProvinces',
      'zone' => 'levelZones',
      'area' => 'levelAreas',
      'parish' => 'levelParishes',
      _ => 'levelUnits',
    },
  );

  /// The plural a level's children are called, in the reader's language.
  static String _childLabel(String level, Strings strings) => strings.get(
    switch (level) {
      'country' => 'levelRegions',
      'region' => 'levelProvinces',
      'province' => 'levelZones',
      'zone' => 'levelAreas',
      'area' => 'levelParishes',
      _ => 'levelUnits',
    },
  );

  Widget _row(
    BuildContext context, {
    required String name,
    required String level,
    required int converts,
    required int members,
    int? direct,
    bool bold = false,
  }) {
    final TextStyle base = TextStyle(
      fontSize: bold ? 14 : 13.5,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      color: bold ? GoYeColors.navy : null,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  style: base,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  direct == null
                      ? level
                      : '$level · ${context.strings.get('ownCount', <String, Object?>{'count': direct})}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: GoYeColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          // Phase 5.4: these were `SizedBox(width: 74)` each, plus a 16 px gap —
          // 164 px of width that could not shrink, which is why the overflow was a
          // constant 159 px at every narrow size instead of scaling with the
          // window. `Flexible` lets them give way to the name, which is the column
          // that has to stay readable.
          Flexible(
            child: _cell(
              '$converts',
              context.strings.get('converts'),
              bold,
            ),
          ),
          // A real gap between the two counts: without it "Converts" and
          // "Members" touched on every drill-down row, the same on each level.
          const SizedBox(width: 16),
          Flexible(child: _cell('$members', context.strings.get('members'), bold)),
          const SizedBox(width: 8),
        ],
      ),
    );
  }

  /// One numeric column of the drill-down row.
  ///
  /// No fixed width any more. It was `SizedBox(width: 74)` and that is what made
  /// the overflow a constant 159 px: two of these plus a 16 px gap is 164 px that
  /// cannot shrink, so the row could not fit a 320 dp screen no matter how narrow
  /// the window got. The caller gives it a `Flexible` share instead, and both lines
  /// ellipsize so a long label ("Baptised" at 2x) does not push the column wider.
  Widget _cell(String value, String label, bool bold) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      Text(
        value,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: bold ? 15 : 14,
          fontWeight: FontWeight.w700,
          color: bold ? GoYeColors.green : GoYeColors.navy,
        ),
      ),
      Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 10.5, color: GoYeColors.textMuted),
      ),
    ],
  );
}

/// Export sheet: CSV for spreadsheets, `.xls` (SpreadsheetML) for a formatted
/// workbook. Both are downloaded with the user's own token and written next to
/// the local database, then the path is shown.
class ExportSheet extends ConsumerStatefulWidget {
  const ExportSheet({super.key, this.unitId});

  final String? unitId;

  /// How a downloaded report is stored. Overridable so a widget test can prove
  /// the whole download path without a filesystem: the test binding has no
  /// `dart:io` platform channels, so the real writer never completes there.
  static Future<SavedExport> Function(String name, String content) writer =
      saveExport;

  /// How a saved file is revealed in the OS file manager. Overridable for the
  /// same reason as [writer]: a widget test has no `explorer.exe`.
  static Future<bool> Function(String path) revealer = revealInFolder;

  static const Key revealKey = Key('export-reveal');

  @override
  ConsumerState<ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<ExportSheet> {
  bool _busy = false;
  String? _saved;
  String? _savedPath;
  String? _error;

  Future<void> _export(String format) async {
    setState(() {
      _busy = true;
      _error = null;
      _saved = null;
    });
    try {
      final ApiClient api = ref.read(apiClientProvider);
      final String body = await api.downloadText(
        '/dashboards/export',
        query: <String, String?>{
          'format': format,
          'unitId': widget.unitId,
        },
      );
      final String ext = format == 'xlsx' ? 'xls' : 'csv';
      final String name = exportFileName('goye-units', extension: ext);
      final SavedExport saved = await ExportSheet.writer(name, body);
      if (mounted) {
        setState(() {
          _busy = false;
          _saved = saved.describe;
          _savedPath = saved.path;
        });
      }
    } on ApiException catch (e) {
      // `context` is used after an await here; `mounted` is what makes that safe,
      // and bumping the guard into the helper would just move the lint.
      if (mounted) _fail(context.strings.errorText(e));
    } catch (e) {
      // Anything else is the platform refusing the write (no permission, no
      // space, or a read-only export directory). Showing it beats a sheet that
      // spins forever with the button disabled.
      if (mounted) {
        _fail(
          context.strings.get(
            'couldNotSaveFile',
            <String, Object?>{'error': e},
          ),
        );
      }
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    // The export sheet can be opened in a short window — the file-manager
    // test runs it at 800x600 — where the copy plus two rows of buttons
    // overflowed by 9.5 logical pixels. A scroll view keeps every control
    // reachable instead of clipping the warning line.
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              context.strings.get('export'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(context.strings.get('everyRowYouMaySee')),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _export('csv'),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: Text(context.strings.get('csv')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : () => _export('xlsx'),
                    icon: const Icon(Icons.grid_on_outlined),
                    label: Text(context.strings.get('excel')),
                  ),
                ),
              ],
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(top: 16),
                child: LinearProgressIndicator(minHeight: 3),
              ),
            if (_saved != null)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      context.strings.get('saved'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    SelectableText(
                      _saved!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: GoYeColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    // On a desktop the file is in Downloads, one folder away from
                    // the person who asked for it; on a phone the path above is
                    // the only way to find it, so this button is desktop-only.
                    if (_savedPath != null &&
                        (Platform.isWindows ||
                            Platform.isMacOS ||
                            Platform.isLinux))
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: ExportSheet.revealKey,
                          onPressed: () => ExportSheet.revealer(_savedPath!),
                          icon: const Icon(Icons.folder_open, size: 18),
                          label: Text(context.strings.get('showInFolder')),
                        ),
                      ),
                  ],
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: GoYeColors.red),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(context.strings.get('close')),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScopeCard extends StatelessWidget {
  const _ScopeCard({required this.session, super.key});

  final SessionState session;

  @override
  Widget build(BuildContext context) {
    final Strings strings = context.strings;
    final String scope = strings.get(session.isAdmin ? 'scopeAdmin' : 'scopeLeader');
    return Card(
      elevation: 0,
      color: GoYeColors.navy.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: GoYeColors.navy.withValues(alpha: 0.12)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const CircleAvatar(
                  backgroundColor: GoYeColors.navy,
                  child: Icon(Icons.person_outline, color: GoYeColors.white),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        session.user?.name ?? '',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        (session.user?.role ?? '').replaceAll('_', ' '),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
                StatusChip(
                  label: session.isAdmin
                      ? context.strings.get('global')
                      : (session.governedLevel ?? '—'),
                  color: session.isAdmin ? GoYeColors.red : GoYeColors.green,
                  icon: Icons.verified_user_outlined,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(scope, style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _AdminBanner extends StatelessWidget {
  const _AdminBanner();

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      color: GoYeColors.green.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: GoYeColors.green.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(context.strings.get('adminGrandTotal')),
      ),
    );
  }
}

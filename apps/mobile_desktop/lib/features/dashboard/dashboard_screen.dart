import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../app_strings.dart';
import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../data/session.dart';
import '../../data/sync_providers.dart';
import '../../theme/app_theme.dart';
import '../shell/sync_badge.dart';

/// Home screen.
///
/// Phase 3.0 shows only what the shell can already prove: who is signed in,
/// which unit their access is scoped to, and whether their writes have reached
/// the server. The KPI tiles, filters and drill-down land in 3.4 on top of the
/// same provider, so nothing here becomes throwaway.
// The `_` annotations are not optional: riverpod 3 passes the ref as the first
// parameter, so a bare `(ref)` lambda does not match `FutureProvider` here.
// ignore: unnecessary_underscores
final FutureProvider<UnitStatsModel> myStatsProvider =
    FutureProvider<UnitStatsModel>((Ref ref) async {
      final ApiClient api = ref.watch(apiClientProvider);
      final ApiResponse<UnitStatsModel> res = await api.statsControllerMe();
      return res.data;
    });

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  static const Key scopeCardKey = Key('dashboard-scope');
  static const Key statsRowKey = Key('dashboard-stats');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    final Strings strings = ref.watch(stringsProvider);
    final AsyncValue<UnitStatsModel> stats = ref.watch(myStatsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.get('dashboard')),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Center(child: SyncBadge()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(syncRunnerProvider.notifier).flush();
          ref.invalidate(myStatsProvider);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            _ScopeCard(session: session, key: DashboardScreen.scopeCardKey),
            const SizedBox(height: 16),
            stats.when(
              data: (UnitStatsModel s) => _StatTiles(stats: s),
              loading: () => const SizedBox(
                height: 140,
                child: LoadingState(),
              ),
              error: (Object error, StackTrace _) => ErrorState(
                message: error is ApiException
                    ? error.message
                    : 'Could not load your totals.',
                onRetry: () => ref.invalidate(myStatsProvider),
              ),
            ),
            const SizedBox(height: 20),
            const _RoadmapCard(),
            const SizedBox(height: 28),
            const Center(
              child: Text(
                '${GoYeStrings.appName} · ${GoYeStrings.builtBy}',
                style: TextStyle(fontSize: 12, color: GoYeColors.textMuted),
              ),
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
    final String scope = session.isAdmin
        ? 'Every country, region, zone, area and parish.'
        : 'Your unit and everything beneath it — never a sibling or a parent.';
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
                  label: session.isAdmin ? 'Global' : (session.governedLevel ?? '—'),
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

class _StatTiles extends StatelessWidget {
  const _StatTiles({required this.stats});

  final UnitStatsModel stats;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      key: DashboardScreen.statsRowKey,
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= 720 ? 4 : 2;
        final List<Widget> tiles = <Widget>[
          _Tile('Converts (own)', stats.directConverts, GoYeColors.navy),
          _Tile('Converts (with below)', stats.totalConverts, GoYeColors.green),
          _Tile('Members (own)', stats.directMembers, GoYeColors.navy),
          _Tile('Members (with below)', stats.totalMembers, GoYeColors.green),
        ];
        return GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: columns,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.9,
          children: tiles,
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.label, this.value, this.color);

  final String label;

  /// `num`, not `int`: the OpenAPI schema declares these counters without an
  /// explicit `type: integer`, so the generated model types them as `double`.
  /// Formatting here keeps that quirk out of the rest of the UI.
  final num value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: GoYeColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Text(
            '${value.round()}',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Honest placeholder: says what is coming and in which sub-step, instead of
/// showing a fake chart.
class _RoadmapCard extends StatelessWidget {
  const _RoadmapCard();

  @override
  Widget build(BuildContext context) {
    const List<List<String>> items = <List<String>>[
      <String>['3.1', 'Hierarchy management — create the levels beneath you'],
      <String>['3.2', 'Converts — register, follow the journey, anywhere offline'],
      <String>['3.3', 'Member register — add, import, export, promote'],
      <String>['3.4', 'Roll-up dashboards — every number drillable to the parish'],
      <String>['3.5', 'Follow-up — Day 1, 3, 7 reminders with escalation'],
      <String>['3.6', 'Tracts — library, WhatsApp sharing, open analytics'],
    ];
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE3E6EB)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Being built in this phase',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            for (final List<String> item in items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    StatusChip(label: item[0], color: GoYeColors.textMuted),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item[1],
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

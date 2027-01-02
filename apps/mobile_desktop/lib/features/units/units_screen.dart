import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/ui_states.dart';
import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../data/dashboard_repository.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';
import '../dashboard/drilldown_screen.dart';
import 'unit_edit_sheet.dart';
import 'unit_form_sheet.dart';

/// A unit as the tree needs it.
class UnitNode {
  const UnitNode({
    required this.id,
    required this.parentId,
    required this.level,
    required this.name,
    required this.path,
    required this.leaderUserId,
    this.code,
    this.address,
    this.leaderName,
    this.leaderPhone,
    this.isActive = true,
  });

  final String id;
  final String? parentId;
  final String level;
  final String name;
  final String path;
  final String? leaderUserId;

  /// The editable details the edit form prefills. Optional here so test
  /// fixtures that build a node by hand keep compiling; [fromModel] fills
  /// them from the API row.
  final String? code;
  final String? address;
  final String? leaderName;
  final String? leaderPhone;
  final bool isActive;

  factory UnitNode.fromModel(OrgUnitModel m) => UnitNode(
    id: m.id,
    parentId: m.parentId,
    level: m.level,
    name: m.name,
    path: m.path,
    leaderUserId: m.leaderUserId,
    code: m.code,
    address: m.address,
    leaderName: m.leaderName,
    leaderPhone: m.leaderPhone,
    isActive: m.isActive,
  );
}

/// Everything I may see, as a flat list (RLS already filtered it).
// ignore: unnecessary_underscores
final FutureProvider<List<UnitNode>> unitsProvider =
    FutureProvider<List<UnitNode>>((Ref ref) async {
      final ApiClient api = ref.watch(apiClientProvider);
      final ApiResponse<List<OrgUnitModel>> res = await api
          .orgUnitsControllerList();
      return res.data.map(UnitNode.fromModel).toList();
    });

/// The subtree beneath one unit, from the flat list.
List<UnitNode> childrenOf(List<UnitNode> all, String? parentId) =>
    all.where((UnitNode u) => u.parentId == parentId).toList();

/// 3.1 — hierarchy management.
///
/// Admin sees every country; a leader sees their own unit and everything below,
/// which is what RLS returns, so the tree can never show a unit the caller may
/// not touch. "Add" is offered only where a child level is legal for this role.
/// Tapping a unit opens its dashboard (the same drill-down the Dashboard
/// uses), and the pencil edits the unit where the caller may write — Admin
/// anywhere, a leader inside the subtree they lead.
class UnitsScreen extends ConsumerStatefulWidget {
  const UnitsScreen({super.key});

  static const Key addButtonKey = Key('units-add');
  static const Key treeKey = Key('units-tree');

  @override
  ConsumerState<UnitsScreen> createState() => _UnitsScreenState();
}

class _UnitsScreenState extends ConsumerState<UnitsScreen> {
  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final AsyncValue<List<UnitNode>> units = ref.watch(unitsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.get('hierarchy')),
        actions: <Widget>[
          if (session.creatableChildLevel != null || session.isAdmin)
            IconButton(
              key: UnitsScreen.addButtonKey,
              tooltip: context.strings.get('addUnit'),
              onPressed: () => _openForm(context, session, null),
              icon: const Icon(Icons.add_location_alt_outlined),
            ),
        ],
      ),
      body: units.when(
        loading: () =>
            LoadingState(message: context.strings.get('loadingHierarchy')),
        error: (Object e, StackTrace _) => ErrorState(
          message: e is ApiException
              ? context.strings.errorText(e)
              : context.strings.get('couldNotLoadUnits'),
          onRetry: () => ref.invalidate(unitsProvider),
        ),
        data: (List<UnitNode> all) {
          if (all.isEmpty) {
            return EmptyState(
              title: context.strings.get('noUnitsYet'),
              message: session.isAdmin
                  ? context.strings.get('startWithCountry')
                  : context.strings.get('unitNoLevelsBelow'),
              icon: Icons.account_tree_outlined,
              action: session.isAdmin
                  ? FilledButton(
                      onPressed: () => _openForm(context, session, null),
                      child: Text(context.strings.get('createCountry')),
                    )
                  : null,
            );
          }

          // Roots: for Admin that is every country; for a leader it is their own
          // unit, because their parent is not visible to them.
          final Set<String> ids = all.map((UnitNode u) => u.id).toSet();
          final List<UnitNode> roots = all
              .where(
                (UnitNode u) =>
                    u.parentId == null || !ids.contains(u.parentId),
              )
              .toList();

          return ListView(
            key: UnitsScreen.treeKey,
            padding: const EdgeInsets.all(12),
            children: <Widget>[
              for (final UnitNode root in roots)
                _UnitTile(
                  unit: root,
                  all: all,
                  session: session,
                  depth: 0,
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openForm(
    BuildContext context,
    SessionState session,
    UnitNode? parent,
  ) async {
    final bool? saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => UnitFormSheet(
        parent: parent,
        session: session,
      ),
    );
    if (saved == true) ref.invalidate(unitsProvider);
  }
}

class _UnitTile extends ConsumerWidget {
  const _UnitTile({
    required this.unit,
    required this.all,
    required this.session,
    required this.depth,
  });

  final UnitNode unit;
  final List<UnitNode> all;
  final SessionState session;
  final int depth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final List<UnitNode> children = childrenOf(all, unit.id);
    final bool canAdd = session.isAdmin
        ? unit.level != 'parish'
        : (session.orgUnitPath != null &&
              unit.path == session.orgUnitPath &&
              session.creatableChildLevel != null);
    final bool canEdit = _canEdit(session, all, unit);

    return Padding(
      padding: EdgeInsets.only(left: depth * 14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Card(
            elevation: 0,
            margin: const EdgeInsets.symmetric(vertical: 4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE3E6EB)),
            ),
            child: ListTile(
              onTap: () => _openUnitDashboard(context, ref, unit),
              leading: Icon(_iconFor(unit.level), color: _colorFor(unit.level)),
              title: Text(unit.name),
              subtitle: Text(
                children.isEmpty
                    ? unit.level
                    : '${unit.level} · ${context.strings.get('levelsBelowCount', <String, Object?>{'count': children.length})}',
                style: const TextStyle(fontSize: 12.5),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (unit.leaderUserId == null)
                    StatusChip(
                      label: context.strings.get('noLeader'),
                      color: GoYeColors.red,
                    ),
                  if (canEdit)
                    IconButton(
                      tooltip: context.strings.get('editUnit'),
                      onPressed: () => showModalBottomSheet<bool>(
                        context: context,
                        isScrollControlled: true,
                        builder: (BuildContext context) =>
                            UnitEditSheet(unit: unit),
                      ).then((bool? saved) {
                        if (saved == true) ref.invalidate(unitsProvider);
                      }),
                      icon: const Icon(Icons.edit_outlined, size: 20),
                    ),
                  if (canAdd)
                    IconButton(
                      tooltip: context.strings.get(
                        'addLevel',
                        <String, Object?>{
                          'level':
                              _childLevel(unit.level) ??
                              context.strings.get('units'),
                        },
                      ),
                      onPressed: () => showModalBottomSheet<bool>(
                        context: context,
                        isScrollControlled: true,
                        builder: (BuildContext context) => UnitFormSheet(
                          parent: unit,
                          session: session,
                        ),
                      ).then((bool? saved) {
                        if (saved == true) ref.invalidate(unitsProvider);
                      }),
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                    ),
                ],
              ),
            ),
          ),
          for (final UnitNode child in children)
            _UnitTile(
              unit: child,
              all: all,
              session: session,
              depth: depth + 1,
            ),
        ],
      ),
    );
  }

  /// Whether the caller may edit this unit: Admin anywhere, or a leader
  /// inside the subtree they lead — the same rule the RLS update policy
  /// enforces (`path <@ app_led_unit_path()`), checked here by walking the
  /// unit's ancestors looking for the caller's own led unit, so the button
  /// is only offered where the server will accept the write.
  static bool _canEdit(SessionState session, List<UnitNode> all, UnitNode unit) {
    if (session.isAdmin) return true;
    final String? me = session.user?.id;
    if (me == null) return false;
    final Map<String, UnitNode> byId = <String, UnitNode>{
      for (final UnitNode u in all) u.id: u,
    };
    UnitNode? current = unit;
    int guard = 0;
    while (current != null && guard++ < 16) {
      if (current.leaderUserId == me) return true;
      final String? parentId = current.parentId;
      current = parentId == null ? null : byId[parentId];
    }
    return false;
  }

  /// Tap a unit → its dashboard: the same drill-down screen the Dashboard
  /// opens. The unit's totals are fetched first because the drill-down's
  /// header chips read them off the [UnitTotal] it is handed; its KPIs and
  /// children table then load by unit id as usual.
  static Future<void> _openUnitDashboard(
    BuildContext context,
    WidgetRef ref,
    UnitNode unit,
  ) async {
    final NavigatorState navigator = Navigator.of(context);
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final strings = context.strings;
    final ApiClient api = ref.read(apiClientProvider);
    try {
      final ApiResponse<UnitStatsModel> res = await api
          .orgUnitsControllerStats(id: unit.id);
      final UnitStatsModel s = res.data;
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => DrilldownScreen(
            unit: UnitTotal(
              id: unit.id,
              name: s.name,
              level: s.level,
              directConverts: s.directConverts,
              totalConverts: s.totalConverts,
              directMembers: s.directMembers,
              totalMembers: s.totalMembers,
            ),
          ),
        ),
      );
    } on ApiException catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(strings.errorText(e))),
      );
    } catch (_) {
      // A decode failure is not an ApiException, and swallowing it here is what
      // made a tapped unit look inert when the stats shape changed underneath
      // the client. Say the load failed; the detail is in the error text.
      messenger.showSnackBar(
        SnackBar(content: Text(strings.get('couldNotLoadUnit'))),
      );
    }
  }

  static String? _childLevel(String level) => SessionState.childLevelOf[level];

  static IconData _iconFor(String level) => switch (level) {
    'country' => Icons.public,
    'region' => Icons.map_outlined,
    'province' => Icons.account_balance_outlined,
    'zone' => Icons.hub_outlined,
    'area' => Icons.location_city_outlined,
    _ => Icons.church_outlined,
  };

  static Color _colorFor(String level) => switch (level) {
    'country' => GoYeColors.red,
    'parish' => GoYeColors.green,
    _ => GoYeColors.navy,
  };
}

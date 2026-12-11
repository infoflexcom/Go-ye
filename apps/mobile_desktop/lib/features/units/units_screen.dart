import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/ui_states.dart';
import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';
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
  });

  final String id;
  final String? parentId;
  final String level;
  final String name;
  final String path;
  final String? leaderUserId;

  factory UnitNode.fromModel(OrgUnitModel m) => UnitNode(
    id: m.id,
    parentId: m.parentId,
    level: m.level,
    name: m.name,
    path: m.path,
    leaderUserId: m.leaderUserId,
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

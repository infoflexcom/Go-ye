import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import 'session.dart';

/// One unit row in a drill-down table.
class UnitTotal {
  const UnitTotal({
    required this.id,
    required this.name,
    required this.level,
    required this.directConverts,
    required this.totalConverts,
    required this.directMembers,
    required this.totalMembers,
    this.isSelf = false,
  });

  final String id;
  final String name;
  final String level;

  /// True for the one row that stands for the unit being drilled into: the
  /// records that unit registered itself. It is shown apart from the children
  /// and must not be tapped through — the unit you are on is not below you.
  final bool isSelf;
  final int directConverts;
  final int totalConverts;
  final int directMembers;
  final int totalMembers;

  factory UnitTotal.fromModel(UnitChildRowModel m) => UnitTotal(
    id: m.unitId,
    name: m.name,
    level: m.level,
    directConverts: m.directConverts,
    totalConverts: m.totalConverts,
    directMembers: m.directMembers,
    totalMembers: m.totalMembers,
    isSelf: m.isSelf,
  );
}

/// The dashboard payload the UI renders, independent of the generated model so
/// a schema change is absorbed in one place.
class DashboardData {
  const DashboardData({
    required this.unitId,
    required this.level,
    required this.name,
    required this.directConverts,
    required this.totalConverts,
    required this.directMembers,
    required this.totalMembers,
    required this.byStage,
    required this.contactedWithin24h,
    required this.followupCompletionRate,
    required this.neglectedConverts,
    required this.baptisedPct,
    required this.plantedPct,
    required this.newThisWeek,
    required this.newThisMonth,
    required this.tractsShared,
  });

  final String unitId;
  final String level;
  final String name;
  final int directConverts;
  final int totalConverts;
  final int directMembers;
  final int totalMembers;
  final List<StageCount> byStage;
  final int contactedWithin24h;
  final int followupCompletionRate;
  final int neglectedConverts;
  final int baptisedPct;
  final int plantedPct;
  final int newThisWeek;
  final int newThisMonth;
  final int tractsShared;

  int stageCount(String stage) => byStage
      .where((StageCount s) => s.stage == stage)
      .fold<int>(0, (int sum, StageCount s) => sum + s.count);

  factory DashboardData.fromModel(DashboardModel m) => DashboardData(
    unitId: m.unitId,
    level: m.level,
    name: m.name,
    directConverts: m.directConverts,
    totalConverts: m.totalConverts,
    directMembers: m.directMembers,
    totalMembers: m.totalMembers,
    byStage: m.byStage
        .map((StageCountModel s) => StageCount(stage: s.stage, count: s.count))
        .toList(),
    contactedWithin24h: m.contactedWithin24h,
    followupCompletionRate: m.followupCompletionRate,
    neglectedConverts: m.neglectedConverts,
    baptisedPct: m.baptisedPct,
    plantedPct: m.plantedPct,
    newThisWeek: m.newThisWeek,
    newThisMonth: m.newThisMonth,
    tractsShared: m.tractsShared,
  );
}

class StageCount {
  const StageCount({required this.stage, required this.count});
  final String stage;
  final int count;
}

/// Dashboard reads. Kept separate from the widgets so the same providers serve
/// the home screen, the Admin drill-down and the export buttons.
class DashboardRepository {
  DashboardRepository(this._api);
  final ApiClient _api;

  Future<DashboardData> forUnit(String? unitId) async {
    // `null` means "my own scope", which the API answers from the caller's
    // token: a leader gets their unit, Admin gets the whole church.
    final ApiResponse<DashboardModel> res = unitId == null
        ? await _api.dashboardsControllerMe()
        : await _api.dashboardsControllerUnit(id: unitId);
    return DashboardData.fromModel(res.data);
  }

  /// The levels directly below a unit.
  ///
  /// A null [unitId] asks for the children of the caller's own scope, which is
  /// what an Admin's global dashboard needs: their scope has no unit row, so
  /// the rows are the countries. That is `GET /dashboards/children`, a route of
  /// its own — building `/dashboards/unit//children` from an empty id 404s.
  Future<List<UnitTotal>> childrenOf(String? unitId) async {
    final ApiResponse<List<UnitChildRowModel>> res = unitId == null
        ? await _api.dashboardsControllerMyChildren()
        : await _api.dashboardsControllerChildren(id: unitId);
    return res.data.map(UnitTotal.fromModel).toList();
  }

  /// Every unit below the scope, all levels down — a country sees its
  /// regions, provinces, zones, areas and parishes; an area sees its parishes.
  ///
  /// The server scopes this to the caller's subtree (RLS plus an explicit path
  /// predicate), so the client can render it as-is. A null [unitId] asks for
  /// everything below the caller's own scope, like [childrenOf].
  Future<List<UnitTotal>> descendantsOf(String? unitId) async {
    final ApiResponse<List<UnitChildRowModel>> res = unitId == null
        ? await _api.dashboardsControllerMyDescendants()
        : await _api.dashboardsControllerDescendants(id: unitId);
    return res.data.map(UnitTotal.fromModel).toList();
  }

  /// The raw URL for a download; the app opens it in the platform browser so
  /// the file lands in the user's Downloads folder with the right name.
  String exportUrl({String format = 'csv', String? unitId}) {
    final String base = _api.baseUrl;
    final String scope = unitId == null ? '' : '&unitId=$unitId';
    return '$base/dashboards/export?format=$format$scope';
  }
}

final Provider<DashboardRepository> dashboardRepositoryProvider =
    Provider<DashboardRepository>(
      (Ref ref) => DashboardRepository(ref.watch(apiClientProvider)),
    );

/// MY dashboard (my unit, or global totals for Admin).
///
/// The `_` annotations are not optional: riverpod 3 passes the ref as the first
/// parameter, so a bare `(ref)` lambda does not match `FutureProvider` here.
// ignore: unnecessary_underscores
final FutureProvider<DashboardData> myDashboardProvider =
    FutureProvider<DashboardData>((Ref ref) async {
      return ref.watch(dashboardRepositoryProvider).forUnit(null);
    });

/// One unit's dashboard, for drill-down.
// ignore: unnecessary_underscores
final unitChildrenProvider =
    FutureProvider.family<List<UnitTotal>, String?>((
      Ref ref,
      String? unitId,
    ) async {
      return ref.watch(dashboardRepositoryProvider).childrenOf(unitId);
    });

/// Every level below a unit (all descendants), for the grouped drill-down.
final unitDescendantsProvider =
    FutureProvider.family<List<UnitTotal>, String?>((
      // ignore: unnecessary_underscores
      Ref ref,
      String? unitId,
    ) async {
      return ref.watch(dashboardRepositoryProvider).descendantsOf(unitId);
    });

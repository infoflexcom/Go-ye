// GENERATED FILE — do not edit by hand.
// Regenerate: python3 tools/gen_dart_client.py
// ignore_for_file: type=lint

import '../api_client.dart';
import 'models.dart';

extension GoYeApi on ApiClient {
  /// Every country individually, with totals
  Future<ApiResponse<List<CountrySummaryModel>>> adminControllerCountries({
    String? bearerToken,
  }) {
    return call<List<CountrySummaryModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/admin/countries',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => CountrySummaryModel.listFromJson(json),
    );
  }

  /// Totals per region under one country + that country's own directs
  Future<ApiResponse<CountryDrilldownModel>> adminControllerRegions({
    required String id, // path
    String? bearerToken,
  }) {
    return call<CountryDrilldownModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/admin/countries/$id/regions',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => CountryDrilldownModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Per-country totals, per-region totals, and the global grand total
  Future<ApiResponse<ChurchSummaryModel>> adminControllerSummary({
    String? bearerToken,
  }) {
    return call<ChurchSummaryModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/admin/summary',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => ChurchSummaryModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Email + password login (admin accounts)
  Future<ApiResponse<AuthResultModel>> authControllerLogin({
    required PasswordLoginDto body,
    String? bearerToken,
  }) {
    return call<AuthResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/auth/login',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => AuthResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Revoke a refresh token
  Future<ApiResponse<dynamic>> authControllerLogout({
    required RefreshDto body,
    String? bearerToken,
  }) {
    return call<dynamic>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/auth/logout',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 204,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Send a 6-digit login code by SMS (mock provider in dev)
  Future<ApiResponse<OTPRequestedModel>> authControllerRequestOtp({
    required RequestOtpDto body,
    String? bearerToken,
  }) {
    return call<OTPRequestedModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/auth/otp/request',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => OTPRequestedModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Exchange phone + code for access and refresh tokens
  Future<ApiResponse<AuthResultModel>> authControllerVerifyOtp({
    required VerifyOtpDto body,
    String? bearerToken,
  }) {
    return call<AuthResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/auth/otp/verify',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => AuthResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Rotate a refresh token
  Future<ApiResponse<TokenPairModel>> authControllerRefresh({
    required RefreshDto body,
    String? bearerToken,
  }) {
    return call<TokenPairModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/auth/refresh',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => TokenPairModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// List converts in your subtree (RLS: own unit + everything below, never siblings)
  Future<ApiResponse<ConvertPageModel>> convertsControllerList({
    String? unitId, // query
    String? stage, // query
    String? search, // query
    int? page, // query
    int? pageSize, // query
    String? bearerToken,
  }) {
    return call<ConvertPageModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/converts',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'unitId': unitId?.toString(),
        'stage': stage?.toString(),
        'search': search?.toString(),
        'page': page?.toString(),
        'pageSize': pageSize?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => ConvertPageModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Register a convert. Any level may create in ITS OWN unit; outside scope = 403.
  Future<ApiResponse<ConvertModel>> convertsControllerCreate({
    required CreateConvertDto body,
    String? bearerToken,
  }) {
    return call<ConvertModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/converts',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => ConvertModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// One convert
  Future<ApiResponse<ConvertModel>> convertsControllerGet({
    required String id, // path
    String? bearerToken,
  }) {
    return call<ConvertModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/converts/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => ConvertModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Edit an own-unit convert (Admin: any). Moving stage logs history.
  Future<ApiResponse<ConvertModel>> convertsControllerUpdate({
    required String id, // path
    required UpdateConvertDto body,
    String? bearerToken,
  }) {
    return call<ConvertModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'PATCH',
      url: '/converts/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => ConvertModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Stage pipeline history
  Future<ApiResponse<List<StageHistoryModel>>> convertsControllerHistory({
    required String id, // path
    String? bearerToken,
  }) {
    return call<List<StageHistoryModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/converts/$id/history',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => StageHistoryModel.listFromJson(json),
    );
  }

  /// Promote a 'Planted in Parish' convert into the member register
  Future<ApiResponse<PromotionResultModel>> convertsControllerPromote({
    required String id, // path
    required PromoteConvertDto body,
    String? bearerToken,
  }) {
    return call<PromotionResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/converts/$id/promote',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => PromotionResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// One row per child unit of my own scope — the drill-down table
  Future<ApiResponse<List<UnitRollupModel>>> dashboardsControllerMyChildren({
    String? bearerToken,
  }) {
    return call<List<UnitRollupModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/dashboards/children',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UnitRollupModel.listFromJson(json),
    );
  }

  /// Export the unit table (own + below) as CSV or Excel-compatible spreadsheet
  Future<ApiResponse<dynamic>> dashboardsControllerExport({
    String? bearerToken,
  }) {
    return call<dynamic>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/dashboards/export',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Every KPI for my unit (own AND including-everything-below), computed from the same rows the lists return
  Future<ApiResponse<DashboardModel>> dashboardsControllerMe({
    String? bearerToken,
  }) {
    return call<DashboardModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/dashboards/me',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => DashboardModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// KPIs for any unit in my scope (tap-to-drill-down)
  Future<ApiResponse<DashboardModel>> dashboardsControllerUnit({
    required String id, // path
    String? bearerToken,
  }) {
    return call<DashboardModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/dashboards/unit/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => DashboardModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// One row per child unit, with totals — what a drill-down table shows
  Future<ApiResponse<List<UnitRollupModel>>> dashboardsControllerChildren({
    required String id, // path
    String? bearerToken,
  }) {
    return call<List<UnitRollupModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/dashboards/unit/$id/children',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UnitRollupModel.listFromJson(json),
    );
  }

  /// Escalate overdue tasks one step (worker > pastor > area leader). Idempotent; accepts a simulated clock.
  Future<ApiResponse<Map<String, dynamic>>> followupControllerEscalate({
    required EscalateDto body,
    String? bearerToken,
  }) {
    return call<Map<String, dynamic>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/followup/escalate',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Due today, overdue, done this week, completion rate
  Future<ApiResponse<FollowupSummaryModel>> followupControllerSummary({
    String? bearerToken,
  }) {
    return call<FollowupSummaryModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/followup/summary',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FollowupSummaryModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Today's tasks (or overdue / all) in my scope
  Future<ApiResponse<List<FollowupTaskModel>>> followupControllerTasks({
    String? scope, // query
    String? assignee, // query
    String? bearerToken,
  }) {
    return call<List<FollowupTaskModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/followup/tasks',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'scope': scope?.toString(),
        'assignee': assignee?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FollowupTaskModel.listFromJson(json),
    );
  }

  /// Mark a reminder DONE with an outcome note
  Future<ApiResponse<FollowupTaskModel>> followupControllerComplete({
    required String id, // path
    required CompleteTaskDto body,
    String? bearerToken,
  }) {
    return call<FollowupTaskModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/followup/tasks/$id/complete',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FollowupTaskModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Liveness + database reachability. No PII, no secrets.
  Future<ApiResponse<HealthModel>> healthControllerHealth({
    String? bearerToken,
  }) {
    return call<HealthModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/health',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => HealthModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Member register for your subtree
  Future<ApiResponse<MemberPageModel>> membersControllerList({
    String? unitId, // query
    String? search, // query
    int? page, // query
    int? pageSize, // query
    String? bearerToken,
  }) {
    return call<MemberPageModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/members',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'unitId': unitId?.toString(),
        'search': search?.toString(),
        'page': page?.toString(),
        'pageSize': pageSize?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => MemberPageModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Add a member to your own unit. Duplicate phone returns a warning, not an error.
  Future<ApiResponse<MemberModel>> membersControllerCreate({
    required CreateMemberDto body,
    String? bearerToken,
  }) {
    return call<MemberModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/members',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => MemberModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Export my visible member register as CSV
  Future<ApiResponse<dynamic>> membersControllerExportCsv({
    String? unitId, // query
    String? bearerToken,
  }) {
    return call<dynamic>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/members/export/csv',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'unitId': unitId?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Import members from a CSV (Excel: "Save as CSV"). Rows are validated individually; duplicate phones are warnings.
  Future<ApiResponse<ImportMembersResultModel>> membersControllerImportMembers({
    required String file, // CSV text (`csv` field)
    String? bearerToken,
  }) {
    return call<ImportMembersResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/members/import',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: {'csv': file},
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => ImportMembersResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// One member
  Future<ApiResponse<MemberModel>> membersControllerGet({
    required String id, // path
    String? bearerToken,
  }) {
    return call<MemberModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/members/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => MemberModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Edit an own-unit member
  Future<ApiResponse<MemberModel>> membersControllerUpdate({
    required String id, // path
    required UpdateMemberDto body,
    String? bearerToken,
  }) {
    return call<MemberModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'PATCH',
      url: '/members/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => MemberModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// List every org unit inside the caller's subtree (Admin: all)
  Future<ApiResponse<List<OrgUnitModel>>> orgUnitsControllerList({
    String? bearerToken,
  }) {
    return call<List<OrgUnitModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/org-units',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => OrgUnitModel.listFromJson(json),
    );
  }

  /// Create a unit: Admin anywhere, or a leader directly beneath the unit they lead. The parent must be exactly one level above.
  Future<ApiResponse<OrgUnitModel>> orgUnitsControllerCreate({
    required CreateOrgUnitDto body,
    String? bearerToken,
  }) {
    return call<OrgUnitModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/org-units',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => OrgUnitModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// One org unit (404 if outside your subtree)
  Future<ApiResponse<OrgUnitModel>> orgUnitsControllerGet({
    required String id, // path
    String? bearerToken,
  }) {
    return call<OrgUnitModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/org-units/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => OrgUnitModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Rename / re-detail a unit (Admin, or the leader of that unit)
  Future<ApiResponse<OrgUnitModel>> orgUnitsControllerUpdate({
    required String id, // path
    required UpdateOrgUnitDto body,
    String? bearerToken,
  }) {
    return call<OrgUnitModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'PATCH',
      url: '/org-units/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => OrgUnitModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Immediate children of a unit — one drill-down step
  Future<ApiResponse<List<OrgUnitModel>>> orgUnitsControllerChildren({
    required String id, // path
    String? bearerToken,
  }) {
    return call<List<OrgUnitModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/org-units/$id/children',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => OrgUnitModel.listFromJson(json),
    );
  }

  /// Move a unit (and its whole subtree) under a new parent. Updates paths + roll-ups.
  Future<ApiResponse<OrgUnitModel>> orgUnitsControllerMove({
    required String id, // path
    required MoveOrgUnitDto body,
    String? bearerToken,
  }) {
    return call<OrgUnitModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'PATCH',
      url: '/org-units/$id/move',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => OrgUnitModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Direct and subtree totals for a unit
  Future<ApiResponse<UnitStatsModel>> orgUnitsControllerStats({
    required String id, // path
    String? bearerToken,
  }) {
    return call<UnitStatsModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/org-units/$id/stats',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UnitStatsModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// My dashboard: own unit's direct AND subtree totals (Admin: global grand totals)
  Future<ApiResponse<UnitStatsModel>> statsControllerMe({
    String? bearerToken,
  }) {
    return call<UnitStatsModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/stats/me',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UnitStatsModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Direct and subtree totals for any unit in my scope
  Future<ApiResponse<UnitStatsModel>> statsControllerUnit({
    required String id, // path
    String? bearerToken,
  }) {
    return call<UnitStatsModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/stats/unit/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UnitStatsModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Compare live counts with the unit_stats cache (drift detector)
  Future<ApiResponse<VerifyCacheModel>> statsControllerVerify({
    required String id, // path
    String? bearerToken,
  }) {
    return call<VerifyCacheModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/stats/unit/$id/verify',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => VerifyCacheModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Open a shared tract (public) — records the open for analytics
  Future<ApiResponse<TractModel>> publicTractsControllerOpen({
    required String token, // path
    String? bearerToken,
  }) {
    return call<TractModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/t/$token',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Published tract library, optionally by language
  Future<ApiResponse<List<TractModel>>> tractsControllerList({
    String? language, // query
    String? bearerToken,
  }) {
    return call<List<TractModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/tracts',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'language': language?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractModel.listFromJson(json),
    );
  }

  /// Upload a tract (Admin CMS)
  Future<ApiResponse<TractModel>> tractsControllerCreate({
    required CreateTractDto body,
    String? bearerToken,
  }) {
    return call<TractModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/tracts',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// CMS view: every tract, drafts included (Admin)
  Future<ApiResponse<List<TractModel>>> tractsControllerListAll({
    String? bearerToken,
  }) {
    return call<List<TractModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/tracts/admin',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractModel.listFromJson(json),
    );
  }

  /// Shares vs opens, per channel and per tract
  Future<ApiResponse<TractAnalyticsModel>> tractsControllerAnalytics({
    String? bearerToken,
  }) {
    return call<TractAnalyticsModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/tracts/analytics',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractAnalyticsModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Shares made in my subtree, with open counts
  Future<ApiResponse<List<TractShareModel>>> tractsControllerShares({
    String? bearerToken,
  }) {
    return call<List<TractShareModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/tracts/shares',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractShareModel.listFromJson(json),
    );
  }

  /// One tract
  Future<ApiResponse<TractModel>> tractsControllerGet({
    required String id, // path
    String? bearerToken,
  }) {
    return call<TractModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/tracts/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Publish or unpublish a tract (Admin)
  Future<ApiResponse<TractModel>> tractsControllerPublish({
    required String id, // path
    String? bearerToken,
  }) {
    return call<TractModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/tracts/$id/publish',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Create a trackable WhatsApp/SMS link
  Future<ApiResponse<TractShareModel>> tractsControllerShare({
    required String id, // path
    required ShareTractDto body,
    String? bearerToken,
  }) {
    return call<TractShareModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/tracts/$id/share',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => TractShareModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// List users (Admin). RLS limits leaders to their own subtree.
  Future<ApiResponse<List<UserModel>>> usersControllerList({
    String? unitId, // query
    String? role, // query
    String? bearerToken,
  }) {
    return call<List<UserModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/users',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'unitId': unitId?.toString(),
        'role': role?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UserModel.listFromJson(json),
    );
  }

  /// Create a user: Admin anywhere, or a leader inside the subtree they lead (3.1 hands a new unit to its leader)
  Future<ApiResponse<UserModel>> usersControllerCreate({
    required CreateUserDto body,
    String? bearerToken,
  }) {
    return call<UserModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/users',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// My own profile (role, unit, language)
  Future<ApiResponse<CallerModel>> usersControllerMe({
    String? bearerToken,
  }) {
    return call<CallerModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/users/me',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => CallerModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// One user in your scope
  Future<ApiResponse<UserModel>> usersControllerGet({
    required String id, // path
    String? bearerToken,
  }) {
    return call<UserModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/users/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Update a user, deactivate, or reset password (Admin, or the leader of the subtree the user belongs to)
  Future<ApiResponse<UserModel>> usersControllerUpdate({
    required String id, // path
    required UpdateUserDto body,
    String? bearerToken,
  }) {
    return call<UserModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'PATCH',
      url: '/users/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UserModel.fromJson(json as Map<String, dynamic>),
    );
  }
}

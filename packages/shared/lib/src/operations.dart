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

  /// Replace an operator-issued password (clears mustChangePassword)
  Future<ApiResponse<AuthResultModel>> authControllerChangePassword({
    required ChangePasswordDto body,
    String? bearerToken,
  }) {
    return call<AuthResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/auth/password/change',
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
    List<String>? status, // query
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
        'status': status?.toString(),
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

  /// Store up to 200 offline converts in one transaction (Phase 4.2). Each row reports its own outcome; replaying a batch is idempotent.
  Future<ApiResponse<SyncBatchResultModel>> convertsControllerBatch({
    required BatchConvertsDto body,
    String? bearerToken,
  }) {
    return call<SyncBatchResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/converts/batch',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => SyncBatchResultModel.fromJson(json as Map<String, dynamic>),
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

  /// Assign a person in my subtree to follow this decision up. Any leader may do it for a decision below them; they do not gain edit rights over it.
  Future<ApiResponse<ConvertModel>> convertsControllerAssignFollowup({
    required String id, // path
    required AssignFollowupDto body,
    String? bearerToken,
  }) {
    return call<ConvertModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/converts/$id/assign-followup',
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

  /// Audit trail of edits and reassignments (Admin only; phones masked to the last 3 digits)
  Future<ApiResponse<dynamic>> convertsControllerAudit({
    required String id, // path
    String? bearerToken,
  }) {
    return call<dynamic>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/converts/$id/audit',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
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
  Future<ApiResponse<List<UnitChildRowModel>>> dashboardsControllerMyChildren({
    String? bearerToken,
  }) {
    return call<List<UnitChildRowModel>>((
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
      decode: (json) => UnitChildRowModel.listFromJson(json),
    );
  }

  /// Every unit below my own scope, all levels down (Country sees Region…Parish; Area sees Parish)
  Future<ApiResponse<List<UnitChildRowModel>>> dashboardsControllerMyDescendants({
    String? bearerToken,
  }) {
    return call<List<UnitChildRowModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/dashboards/descendants',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UnitChildRowModel.listFromJson(json),
    );
  }

  /// Export the unit table (own + below) as CSV or Excel-compatible spreadsheet
  Future<ApiResponse<dynamic>> dashboardsControllerExport({
    String? unitId, // query
    String? level, // query
    String? format, // query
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
      query: buildQuery(<String, String?>{
        'unitId': unitId?.toString(),
        'level': level?.toString(),
        'format': format?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Every KPI for my unit (own AND including-everything-below), computed from the same rows the lists return
  Future<ApiResponse<DashboardModel>> dashboardsControllerMe({
    String? unitId, // query
    String? level, // query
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
      query: buildQuery(<String, String?>{
        'unitId': unitId?.toString(),
        'level': level?.toString(),
      }),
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
  Future<ApiResponse<List<UnitChildRowModel>>> dashboardsControllerChildren({
    required String id, // path
    String? bearerToken,
  }) {
    return call<List<UnitChildRowModel>>((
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
      decode: (json) => UnitChildRowModel.listFromJson(json),
    );
  }

  /// Every unit below one unit in my scope, all levels down, with totals
  Future<ApiResponse<List<UnitChildRowModel>>> dashboardsControllerDescendants({
    required String id, // path
    String? bearerToken,
  }) {
    return call<List<UnitChildRowModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/dashboards/unit/$id/descendants',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UnitChildRowModel.listFromJson(json),
    );
  }

  /// The feature-request log, most-wanted first. Any user.
  Future<ApiResponse<List<FeatureRequestModel>>> featureRequestControllerList({
    String? status, // query
    String? bearerToken,
  }) {
    return call<List<FeatureRequestModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/feature-requests',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'status': status?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeatureRequestModel.listFromJson(json),
    );
  }

  /// Propose an idea.
  Future<ApiResponse<FeatureRequestModel>> featureRequestControllerCreate({
    required CreateFeatureDto body,
    String? bearerToken,
  }) {
    return call<FeatureRequestModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/feature-requests',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeatureRequestModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Admin: decide on an idea, and name the release when it ships.
  Future<ApiResponse<FeatureRequestModel>> featureRequestControllerUpdate({
    required String id, // path
    required UpdateFeatureDto body,
    String? bearerToken,
  }) {
    return call<FeatureRequestModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'PATCH',
      url: '/feature-requests/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeatureRequestModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Withdraw your vote. Idempotent.
  Future<ApiResponse<FeatureRequestModel>> featureRequestControllerUnvote({
    required String id, // path
    String? bearerToken,
  }) {
    return call<FeatureRequestModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'DELETE',
      url: '/feature-requests/$id/vote',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeatureRequestModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Vote for an idea. Idempotent — a second tap changes nothing.
  Future<ApiResponse<FeatureRequestModel>> featureRequestControllerVote({
    required String id, // path
    String? bearerToken,
  }) {
    return call<FeatureRequestModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/feature-requests/$id/vote',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeatureRequestModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Send feedback. Any signed-in user.
  Future<ApiResponse<FeedbackModel>> feedbackControllerCreate({
    required CreateFeedbackDto body,
    String? bearerToken,
  }) {
    return call<FeedbackModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/feedback',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeedbackModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Admin: everything users have sent, unhandled first.
  Future<ApiResponse<FeedbackInboxModel>> feedbackControllerInbox({
    String? status, // query
    double? limit, // query
    double? offset, // query
    String? bearerToken,
  }) {
    return call<FeedbackInboxModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/feedback/inbox',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'status': status?.toString(),
        'limit': limit?.toString(),
        'offset': offset?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeedbackInboxModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Your own feedback, newest first, with Admin’s replies.
  Future<ApiResponse<List<FeedbackModel>>> feedbackControllerMine({
    String? bearerToken,
  }) {
    return call<List<FeedbackModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/feedback/mine',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeedbackModel.listFromJson(json),
    );
  }

  /// Admin: record the status and the reply to a message.
  Future<ApiResponse<FeedbackModel>> feedbackControllerUpdate({
    required String id, // path
    required UpdateFeedbackDto body,
    String? bearerToken,
  }) {
    return call<FeedbackModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'PATCH',
      url: '/feedback/$id',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FeedbackModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// People in my scope I may assign to follow a New Decision up (my own subtree; Admin: anyone)
  Future<ApiResponse<List<FollowupAssigneeModel>>> followupControllerAssignees({
    String? bearerToken,
  }) {
    return call<List<FollowupAssigneeModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/followup/assignees',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => FollowupAssigneeModel.listFromJson(json),
    );
  }

  /// Escalate overdue tasks one step for the caller's visible tasks (worker > pastor > area leader). Each call moves a task one step, so it is not idempotent. The scheduled hourly job is the automatic path and allows one step per 24 h. Accepts a simulated clock.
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

  /// Quarterly or annual KPI report: Admin sees totals by country and region; other users see their own unit and below. The 60% follow-up target is stated and judged
  Future<ApiResponse<KpiReportModel>> kpisControllerReport({
    String? from, // query
    String? to, // query
    String? quarter, // query
    String? year, // query
    String? countryId, // query
    String? bearerToken,
  }) {
    return call<KpiReportModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/kpis/report',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'from': from?.toString(),
        'to': to?.toString(),
        'quarter': quarter?.toString(),
        'year': year?.toString(),
        'countryId': countryId?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => KpiReportModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// The same report as CSV, an Excel spreadsheet, or a PDF
  Future<ApiResponse<dynamic>> kpisControllerExport({
    String? from, // query
    String? to, // query
    String? quarter, // query
    String? year, // query
    String? countryId, // query
    String? format, // query
    String? bearerToken,
  }) {
    return call<dynamic>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/kpis/report/export',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'from': from?.toString(),
        'to': to?.toString(),
        'quarter': quarter?.toString(),
        'year': year?.toString(),
        'countryId': countryId?.toString(),
        'format': format?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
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

  /// Edit a member in your subtree (leaders: own unit and everything below; Admin: any)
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

  /// Audit trail of member edits (Admin only; phones masked to the last 3 digits)
  Future<ApiResponse<dynamic>> membersControllerAudit({
    required String id, // path
    String? bearerToken,
  }) {
    return call<dynamic>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/members/$id/audit',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Prometheus-format metrics: uptime, request counts, latency, errors
  Future<ApiResponse<dynamic>> monitoringControllerMetricsText({
    String? bearerToken,
  }) {
    return call<dynamic>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/metrics',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// My in-app notifications (unread first). Push is not sent.
  Future<ApiResponse<List<Map<String, dynamic>>>> notificationsControllerList({
    String? bearerToken,
  }) {
    return call<List<Map<String, dynamic>>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/notifications',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Register this device for push. A token another user held is taken over by the caller.
  Future<ApiResponse<RegisterDeviceResult>> notificationsControllerRegister({
    required RegisterDeviceDto body,
    String? bearerToken,
  }) {
    return call<RegisterDeviceResult>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/notifications/devices',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => RegisterDeviceResult.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Forget this device (sign-out)
  Future<ApiResponse<dynamic>> notificationsControllerUnregister({
    required String token, // path
    String? bearerToken,
  }) {
    return call<dynamic>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'DELETE',
      url: '/notifications/devices/$token',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 204,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Send pending push notifications now (Admin, manual). The scheduler runs the same dispatch every minute, so this is for a manual nudge. Reports what was sent and what waits for credentials.
  Future<ApiResponse<Map<String, dynamic>>> notificationsControllerDispatch({
    String? bearerToken,
  }) {
    return call<Map<String, dynamic>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/notifications/dispatch',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Monthly message spend and remaining cap per channel (Admin)
  Future<ApiResponse<MessageUsageReportModel>> notificationsControllerUsage({
    String? bearerToken,
  }) {
    return call<MessageUsageReportModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/notifications/usage',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => MessageUsageReportModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Mark one of my notifications as read
  Future<ApiResponse<Map<String, dynamic>>> notificationsControllerMarkRead({
    required String id, // path
    String? bearerToken,
  }) {
    return call<Map<String, dynamic>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/notifications/$id/read',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
    );
  }

  /// Database health, sync backlog and message spend, each with a status of ok/warn/critical
  Future<ApiResponse<OperationsReportModel>> monitoringControllerOperations({
    int? windowHours, // query
    String? bearerToken,
  }) {
    return call<OperationsReportModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/operations',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'windowHours': windowHours?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => OperationsReportModel.fromJson(json as Map<String, dynamic>),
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

  /// The consent wording currently in force (shown before any form)
  Future<ApiResponse<ConsentTextModel>> privacyControllerConsentText({
    String? bearerToken,
  }) {
    return call<ConsentTextModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/privacy/consent-text',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => ConsentTextModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Retention policy as data, so the app can state it honestly
  Future<ApiResponse<List<RetentionPolicyModel>>> privacyControllerRetention({
    String? bearerToken,
  }) {
    return call<List<RetentionPolicyModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/privacy/retention',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => RetentionPolicyModel.listFromJson(json),
    );
  }

  /// How many rows the next retention run would remove, per table
  Future<ApiResponse<List<RetentionCandidateModel>>> privacyControllerRetentionCandidates({
    String? bearerToken,
  }) {
    return call<List<RetentionCandidateModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/privacy/retention/candidates',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => RetentionCandidateModel.listFromJson(json),
    );
  }

  /// Consent state and full history for one person
  Future<ApiResponse<ConsentModel>> privacyControllerConsent({
    required String entity, // path
    required String id, // path
    String? bearerToken,
  }) {
    return call<ConsentModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/privacy/$entity/$id/consent',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => ConsentModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Record a consent event (granted / withdrawn / reaffirmed)
  Future<ApiResponse<ConsentResultModel>> privacyControllerRecordConsent({
    required String entity, // path
    required String id, // path
    required ConsentRecordDto body,
    String? bearerToken,
  }) {
    return call<ConsentResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/privacy/$entity/$id/consent',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => ConsentResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// One-tap "remove my data": clears every identifying field, keeps the counts and the audit row
  Future<ApiResponse<ErasureResultModel>> privacyControllerErase({
    required String entity, // path
    required String id, // path
    required EraseDto body,
    String? bearerToken,
  }) {
    return call<ErasureResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/privacy/$entity/$id/erase',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: body.toJson(),
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => ErasureResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Everything held about one person, as one JSON document
  Future<ApiResponse<PersonExportModel>> privacyControllerExportPerson({
    required String entity, // path
    required String id, // path
    String? bearerToken,
  }) {
    return call<PersonExportModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/privacy/$entity/$id/export',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => PersonExportModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Latest published release for a platform, and whether this build must update
  Future<ApiResponse<UpdateCheckModel>> releasesControllerCheck({
    String? bearerToken,
  }) {
    return call<UpdateCheckModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/releases/latest',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => UpdateCheckModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Security settings in force, plus any production-boot problems
  Future<ApiResponse<SecuritySettingsModel>> securityControllerSettings({
    String? bearerToken,
  }) {
    return call<SecuritySettingsModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/security/settings',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => SecuritySettingsModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// Clear a lockout after the user has been identified offline
  Future<ApiResponse<UnlockResultModel>> securityControllerUnlock({
    required String id, // path
    String? bearerToken,
  }) {
    return call<UnlockResultModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'POST',
      url: '/security/users/$id/unlock',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 201,
    ),
      bearerToken: bearerToken,
      decode: (json) => UnlockResultModel.fromJson(json as Map<String, dynamic>),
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

  /// Edits that overwrote a newer row, newest first (RLS-scoped)
  Future<ApiResponse<List<SyncConflictModel>>> syncControllerList({
    String? entity, // query
    int? limit, // query
    String? bearerToken,
  }) {
    return call<List<SyncConflictModel>>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/sync/conflicts',
      baseUrl: baseUrl,
      headers: headers,
      query: buildQuery(<String, String?>{
        'entity': entity?.toString(),
        'limit': limit?.toString(),
      }),
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => SyncConflictModel.listFromJson(json),
    );
  }

  /// Reachability, server clock, batch size and open conflict count
  Future<ApiResponse<SyncStatusModel>> syncControllerStatus({
    String? bearerToken,
  }) {
    return call<SyncStatusModel>((
      String baseUrl,
      Map<String, String> headers,
    ) => ApiRequest(
      method: 'GET',
      url: '/sync/status',
      baseUrl: baseUrl,
      headers: headers,
      query: null,
      body: null,
      expectStatus: 200,
    ),
      bearerToken: bearerToken,
      decode: (json) => SyncStatusModel.fromJson(json as Map<String, dynamic>),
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

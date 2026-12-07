// GENERATED FILE — do not edit by hand.
// Regenerate: python3 tools/gen_dart_client.py
// ignore_for_file: type=lint

import '../api_client.dart';
import 'models.dart';

extension GoYeApi on ApiClient {
  /// Every country individually, with totals
  Future<ApiResponse<List<CountrySummaryModel>>> AdminControllerCountries({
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
  Future<ApiResponse<CountryDrilldownModel>> AdminControllerRegions({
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
  Future<ApiResponse<ChurchSummaryModel>> AdminControllerSummary({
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
  Future<ApiResponse<AuthResultModel>> AuthControllerLogin({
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
  Future<ApiResponse<dynamic>> AuthControllerLogout({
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
  Future<ApiResponse<OTPRequestedModel>> AuthControllerRequestOtp({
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
  Future<ApiResponse<AuthResultModel>> AuthControllerVerifyOtp({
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
  Future<ApiResponse<TokenPairModel>> AuthControllerRefresh({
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
  Future<ApiResponse<ConvertPageModel>> ConvertsControllerList({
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
  Future<ApiResponse<ConvertModel>> ConvertsControllerCreate({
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
  Future<ApiResponse<ConvertModel>> ConvertsControllerGet({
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
  Future<ApiResponse<ConvertModel>> ConvertsControllerUpdate({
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
  Future<ApiResponse<List<StageHistoryModel>>> ConvertsControllerHistory({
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
  Future<ApiResponse<PromotionResultModel>> ConvertsControllerPromote({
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

  /// Liveness + database reachability. No PII, no secrets.
  Future<ApiResponse<HealthModel>> HealthControllerHealth({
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
  Future<ApiResponse<MemberPageModel>> MembersControllerList({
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
  Future<ApiResponse<MemberModel>> MembersControllerCreate({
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

  /// One member
  Future<ApiResponse<MemberModel>> MembersControllerGet({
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
  Future<ApiResponse<MemberModel>> MembersControllerUpdate({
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
  Future<ApiResponse<List<OrgUnitModel>>> OrgUnitsControllerList({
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

  /// Create a unit (Admin). Parent must be exactly one level above.
  Future<ApiResponse<OrgUnitModel>> OrgUnitsControllerCreate({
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
  Future<ApiResponse<OrgUnitModel>> OrgUnitsControllerGet({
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

  /// Rename / re-detail a unit (Admin)
  Future<ApiResponse<OrgUnitModel>> OrgUnitsControllerUpdate({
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
  Future<ApiResponse<List<OrgUnitModel>>> OrgUnitsControllerChildren({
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
  Future<ApiResponse<OrgUnitModel>> OrgUnitsControllerMove({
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
  Future<ApiResponse<UnitStatsModel>> OrgUnitsControllerStats({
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
  Future<ApiResponse<UnitStatsModel>> StatsControllerMe({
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
  Future<ApiResponse<UnitStatsModel>> StatsControllerUnit({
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
  Future<ApiResponse<VerifyCacheModel>> StatsControllerVerify({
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

  /// List users (Admin). RLS limits leaders to their own subtree.
  Future<ApiResponse<List<UserModel>>> UsersControllerList({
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

  /// Create a user (Admin)
  Future<ApiResponse<UserModel>> UsersControllerCreate({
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
  Future<ApiResponse<CallerModel>> UsersControllerMe({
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
  Future<ApiResponse<UserModel>> UsersControllerGet({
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

  /// Update a user, deactivate, or reset password (Admin)
  Future<ApiResponse<UserModel>> UsersControllerUpdate({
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

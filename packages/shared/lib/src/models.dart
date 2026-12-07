// GENERATED FILE — do not edit by hand.
// Source: apps/api/openapi.json, which the NestJS app emits about itself.
// Regenerate: python3 tools/gen_dart_client.py
// ignore_for_file: type=lint, unused_field, unnecessary_cast

/// `AuthResultModel` from the OpenAPI schema.
class AuthResultModel {
  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final SessionUserModel user;

  const AuthResultModel({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.user,
  });

  factory AuthResultModel.fromJson(Map<String, dynamic> json) {
    return AuthResultModel(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      expiresIn: (json['expiresIn'] as num).toInt(),
      user: SessionUserModel.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (accessToken != null) map['accessToken'] = accessToken;
    if (refreshToken != null) map['refreshToken'] = refreshToken;
    if (expiresIn != null) map['expiresIn'] = expiresIn;
    if (user != null) map['user'] = user!.toJson();
    return map;
  }

  AuthResultModel copyWith({
    String? accessToken,
    String? refreshToken,
    int? expiresIn,
    SessionUserModel? user,
  }) {
    return AuthResultModel(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresIn: expiresIn ?? this.expiresIn,
      user: user ?? this.user,
    );
  }

  static List<AuthResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => AuthResultModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CallerModel` from the OpenAPI schema.
class CallerModel {
  final String id;
  final String role;
  final String? orgUnitId;
  final String? orgUnitPath;
  final String? language;

  const CallerModel({
    required this.id,
    required this.role,
    this.orgUnitId,
    this.orgUnitPath,
    this.language,
  });

  factory CallerModel.fromJson(Map<String, dynamic> json) {
    return CallerModel(
      id: json['id'] as String,
      role: json['role'] as String,
      orgUnitId: json['org_unit_id'] as String?,
      orgUnitPath: json['org_unit_path'] as String?,
      language: json['language'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (role != null) map['role'] = role;
    if (orgUnitId != null) map['org_unit_id'] = orgUnitId;
    if (orgUnitPath != null) map['org_unit_path'] = orgUnitPath;
    if (language != null) map['language'] = language;
    return map;
  }

  CallerModel copyWith({
    String? id,
    String? role,
    String? orgUnitId,
    String? orgUnitPath,
    String? language,
  }) {
    return CallerModel(
      id: id ?? this.id,
      role: role ?? this.role,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      orgUnitPath: orgUnitPath ?? this.orgUnitPath,
      language: language ?? this.language,
    );
  }

  static List<CallerModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CallerModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ChurchSummaryModel` from the OpenAPI schema.
class ChurchSummaryModel {
  final List<CountrySummaryModel> countries;
  final List<RegionChartModel> regions;
  final List<StageTotal> byStage;
  final int totalConverts;
  final int totalMembers;
  final int totalUnits;
  final int totalUsers;
  final int convertsThisWeek;

  const ChurchSummaryModel({
    required this.countries,
    required this.regions,
    required this.byStage,
    required this.totalConverts,
    required this.totalMembers,
    required this.totalUnits,
    required this.totalUsers,
    required this.convertsThisWeek,
  });

  factory ChurchSummaryModel.fromJson(Map<String, dynamic> json) {
    return ChurchSummaryModel(
      countries: (json['countries'] as List<dynamic>).map((e) => CountrySummaryModel.fromJson(e as Map<String, dynamic>)).toList(),
      regions: (json['regions'] as List<dynamic>).map((e) => RegionChartModel.fromJson(e as Map<String, dynamic>)).toList(),
      byStage: (json['byStage'] as List<dynamic>).map((e) => StageTotal.fromJson(e as Map<String, dynamic>)).toList(),
      totalConverts: (json['totalConverts'] as num).toInt(),
      totalMembers: (json['totalMembers'] as num).toInt(),
      totalUnits: (json['totalUnits'] as num).toInt(),
      totalUsers: (json['totalUsers'] as num).toInt(),
      convertsThisWeek: (json['convertsThisWeek'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (countries != null) map['countries'] = countries!.map((e) => e.toJson()).toList();
    if (regions != null) map['regions'] = regions!.map((e) => e.toJson()).toList();
    if (byStage != null) map['byStage'] = byStage!.map((e) => e.toJson()).toList();
    if (totalConverts != null) map['totalConverts'] = totalConverts;
    if (totalMembers != null) map['totalMembers'] = totalMembers;
    if (totalUnits != null) map['totalUnits'] = totalUnits;
    if (totalUsers != null) map['totalUsers'] = totalUsers;
    if (convertsThisWeek != null) map['convertsThisWeek'] = convertsThisWeek;
    return map;
  }

  ChurchSummaryModel copyWith({
    List<CountrySummaryModel>? countries,
    List<RegionChartModel>? regions,
    List<StageTotal>? byStage,
    int? totalConverts,
    int? totalMembers,
    int? totalUnits,
    int? totalUsers,
    int? convertsThisWeek,
  }) {
    return ChurchSummaryModel(
      countries: countries ?? this.countries,
      regions: regions ?? this.regions,
      byStage: byStage ?? this.byStage,
      totalConverts: totalConverts ?? this.totalConverts,
      totalMembers: totalMembers ?? this.totalMembers,
      totalUnits: totalUnits ?? this.totalUnits,
      totalUsers: totalUsers ?? this.totalUsers,
      convertsThisWeek: convertsThisWeek ?? this.convertsThisWeek,
    );
  }

  static List<ChurchSummaryModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ChurchSummaryModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ConvertModel` from the OpenAPI schema.
class ConvertModel {
  final String id;
  final String fullName;
  final String? phone;
  final String? gender;
  final String? ageRange;
  final String? address;
  final String stage;
  final String status;
  final String ownerOrgUnitId;
  final String? assignedParishId;
  final String? assignedFollowupUserId;
  final String decisionDate;
  final String? language;
  final String? notes;
  final bool consentGiven;
  final String createdAt;
  final String updatedAt;
  final String? ownerUnitName;

  const ConvertModel({
    required this.id,
    required this.fullName,
    this.phone,
    this.gender,
    this.ageRange,
    this.address,
    required this.stage,
    required this.status,
    required this.ownerOrgUnitId,
    this.assignedParishId,
    this.assignedFollowupUserId,
    required this.decisionDate,
    this.language,
    this.notes,
    required this.consentGiven,
    required this.createdAt,
    required this.updatedAt,
    this.ownerUnitName,
  });

  factory ConvertModel.fromJson(Map<String, dynamic> json) {
    return ConvertModel(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      phone: json['phone'] as String?,
      gender: json['gender'] as String?,
      ageRange: json['age_range'] as String?,
      address: json['address'] as String?,
      stage: json['stage'] as String,
      status: json['status'] as String,
      ownerOrgUnitId: json['owner_org_unit_id'] as String,
      assignedParishId: json['assigned_parish_id'] as String?,
      assignedFollowupUserId: json['assigned_followup_user_id'] as String?,
      decisionDate: json['decision_date'] as String,
      language: json['language'] as String?,
      notes: json['notes'] as String?,
      consentGiven: json['consent_given'] as bool,
      createdAt: json['created_at'] as String,
      updatedAt: json['updated_at'] as String,
      ownerUnitName: json['owner_unit_name'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (fullName != null) map['full_name'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (gender != null) map['gender'] = gender;
    if (ageRange != null) map['age_range'] = ageRange;
    if (address != null) map['address'] = address;
    if (stage != null) map['stage'] = stage;
    if (status != null) map['status'] = status;
    if (ownerOrgUnitId != null) map['owner_org_unit_id'] = ownerOrgUnitId;
    if (assignedParishId != null) map['assigned_parish_id'] = assignedParishId;
    if (assignedFollowupUserId != null) map['assigned_followup_user_id'] = assignedFollowupUserId;
    if (decisionDate != null) map['decision_date'] = decisionDate;
    if (language != null) map['language'] = language;
    if (notes != null) map['notes'] = notes;
    if (consentGiven != null) map['consent_given'] = consentGiven;
    if (createdAt != null) map['created_at'] = createdAt;
    if (updatedAt != null) map['updated_at'] = updatedAt;
    if (ownerUnitName != null) map['owner_unit_name'] = ownerUnitName;
    return map;
  }

  ConvertModel copyWith({
    String? id,
    String? fullName,
    String? phone,
    String? gender,
    String? ageRange,
    String? address,
    String? stage,
    String? status,
    String? ownerOrgUnitId,
    String? assignedParishId,
    String? assignedFollowupUserId,
    String? decisionDate,
    String? language,
    String? notes,
    bool? consentGiven,
    String? createdAt,
    String? updatedAt,
    String? ownerUnitName,
  }) {
    return ConvertModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
      ageRange: ageRange ?? this.ageRange,
      address: address ?? this.address,
      stage: stage ?? this.stage,
      status: status ?? this.status,
      ownerOrgUnitId: ownerOrgUnitId ?? this.ownerOrgUnitId,
      assignedParishId: assignedParishId ?? this.assignedParishId,
      assignedFollowupUserId: assignedFollowupUserId ?? this.assignedFollowupUserId,
      decisionDate: decisionDate ?? this.decisionDate,
      language: language ?? this.language,
      notes: notes ?? this.notes,
      consentGiven: consentGiven ?? this.consentGiven,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      ownerUnitName: ownerUnitName ?? this.ownerUnitName,
    );
  }

  static List<ConvertModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ConvertModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ConvertPageModel` from the OpenAPI schema.
class ConvertPageModel {
  final int page;
  final int pageSize;
  final double total;
  final List<ConvertModel> data;

  const ConvertPageModel({
    required this.page,
    required this.pageSize,
    required this.total,
    required this.data,
  });

  factory ConvertPageModel.fromJson(Map<String, dynamic> json) {
    return ConvertPageModel(
      page: (json['page'] as num).toInt(),
      pageSize: (json['pageSize'] as num).toInt(),
      total: (json['total'] as num).toDouble(),
      data: (json['data'] as List<dynamic>).map((e) => ConvertModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (page != null) map['page'] = page;
    if (pageSize != null) map['pageSize'] = pageSize;
    if (total != null) map['total'] = total;
    if (data != null) map['data'] = data!.map((e) => e.toJson()).toList();
    return map;
  }

  ConvertPageModel copyWith({
    int? page,
    int? pageSize,
    double? total,
    List<ConvertModel>? data,
  }) {
    return ConvertPageModel(
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      total: total ?? this.total,
      data: data ?? this.data,
    );
  }

  static List<ConvertPageModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ConvertPageModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CountryDrilldownModel` from the OpenAPI schema.
class CountryDrilldownModel {
  final CountryTotalsModel country;
  final List<RegionRollupModel> regions;
  final CountryTotalsModel totals;

  const CountryDrilldownModel({
    required this.country,
    required this.regions,
    required this.totals,
  });

  factory CountryDrilldownModel.fromJson(Map<String, dynamic> json) {
    return CountryDrilldownModel(
      country: CountryTotalsModel.fromJson(json['country'] as Map<String, dynamic>),
      regions: (json['regions'] as List<dynamic>).map((e) => RegionRollupModel.fromJson(e as Map<String, dynamic>)).toList(),
      totals: CountryTotalsModel.fromJson(json['totals'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (country != null) map['country'] = country!.toJson();
    if (regions != null) map['regions'] = regions!.map((e) => e.toJson()).toList();
    if (totals != null) map['totals'] = totals!.toJson();
    return map;
  }

  CountryDrilldownModel copyWith({
    CountryTotalsModel? country,
    List<RegionRollupModel>? regions,
    CountryTotalsModel? totals,
  }) {
    return CountryDrilldownModel(
      country: country ?? this.country,
      regions: regions ?? this.regions,
      totals: totals ?? this.totals,
    );
  }

  static List<CountryDrilldownModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CountryDrilldownModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CountrySummaryModel` from the OpenAPI schema.
class CountrySummaryModel {
  final String countryId;
  final String name;
  final int regionCount;
  final int directConverts;
  final int totalConverts;
  final int directMembers;
  final int totalMembers;

  const CountrySummaryModel({
    required this.countryId,
    required this.name,
    required this.regionCount,
    required this.directConverts,
    required this.totalConverts,
    required this.directMembers,
    required this.totalMembers,
  });

  factory CountrySummaryModel.fromJson(Map<String, dynamic> json) {
    return CountrySummaryModel(
      countryId: json['countryId'] as String,
      name: json['name'] as String,
      regionCount: (json['regionCount'] as num).toInt(),
      directConverts: (json['directConverts'] as num).toInt(),
      totalConverts: (json['totalConverts'] as num).toInt(),
      directMembers: (json['directMembers'] as num).toInt(),
      totalMembers: (json['totalMembers'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (countryId != null) map['countryId'] = countryId;
    if (name != null) map['name'] = name;
    if (regionCount != null) map['regionCount'] = regionCount;
    if (directConverts != null) map['directConverts'] = directConverts;
    if (totalConverts != null) map['totalConverts'] = totalConverts;
    if (directMembers != null) map['directMembers'] = directMembers;
    if (totalMembers != null) map['totalMembers'] = totalMembers;
    return map;
  }

  CountrySummaryModel copyWith({
    String? countryId,
    String? name,
    int? regionCount,
    int? directConverts,
    int? totalConverts,
    int? directMembers,
    int? totalMembers,
  }) {
    return CountrySummaryModel(
      countryId: countryId ?? this.countryId,
      name: name ?? this.name,
      regionCount: regionCount ?? this.regionCount,
      directConverts: directConverts ?? this.directConverts,
      totalConverts: totalConverts ?? this.totalConverts,
      directMembers: directMembers ?? this.directMembers,
      totalMembers: totalMembers ?? this.totalMembers,
    );
  }

  static List<CountrySummaryModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CountrySummaryModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CountryTotalsModel` from the OpenAPI schema.
class CountryTotalsModel {
  final String id;
  final String name;
  final int directConverts;
  final int totalConverts;
  final int totalMembers;

  const CountryTotalsModel({
    required this.id,
    required this.name,
    required this.directConverts,
    required this.totalConverts,
    required this.totalMembers,
  });

  factory CountryTotalsModel.fromJson(Map<String, dynamic> json) {
    return CountryTotalsModel(
      id: json['id'] as String,
      name: json['name'] as String,
      directConverts: (json['directConverts'] as num).toInt(),
      totalConverts: (json['totalConverts'] as num).toInt(),
      totalMembers: (json['totalMembers'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (name != null) map['name'] = name;
    if (directConverts != null) map['directConverts'] = directConverts;
    if (totalConverts != null) map['totalConverts'] = totalConverts;
    if (totalMembers != null) map['totalMembers'] = totalMembers;
    return map;
  }

  CountryTotalsModel copyWith({
    String? id,
    String? name,
    int? directConverts,
    int? totalConverts,
    int? totalMembers,
  }) {
    return CountryTotalsModel(
      id: id ?? this.id,
      name: name ?? this.name,
      directConverts: directConverts ?? this.directConverts,
      totalConverts: totalConverts ?? this.totalConverts,
      totalMembers: totalMembers ?? this.totalMembers,
    );
  }

  static List<CountryTotalsModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CountryTotalsModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CreateConvertDto` from the OpenAPI schema.
class CreateConvertDto {
  final String fullName;
  final String? phone;
  final String? gender;
  final String? ageRange;
  final String? address;
  final String? decisionDate;
  final String? language;
  final String? notes;
  final bool consentGiven;
  final String ownerOrgUnitId;
  final String? assignedParishId;
  final String? assignedFollowupUserId;
  final String? clientUuid;

  const CreateConvertDto({
    required this.fullName,
    this.phone,
    this.gender,
    this.ageRange,
    this.address,
    this.decisionDate,
    this.language,
    this.notes,
    required this.consentGiven,
    required this.ownerOrgUnitId,
    this.assignedParishId,
    this.assignedFollowupUserId,
    this.clientUuid,
  });

  factory CreateConvertDto.fromJson(Map<String, dynamic> json) {
    return CreateConvertDto(
      fullName: (json['fullName'] ?? json['full_name']) as String,
      phone: json['phone'] as String?,
      gender: json['gender'] as String?,
      ageRange: (json['ageRange'] ?? json['age_range']) as String?,
      address: json['address'] as String?,
      decisionDate: (json['decisionDate'] ?? json['decision_date']) as String?,
      language: json['language'] as String?,
      notes: json['notes'] as String?,
      consentGiven: (json['consentGiven'] ?? json['consent_given']) as bool,
      ownerOrgUnitId: (json['ownerOrgUnitId'] ?? json['owner_org_unit_id']) as String,
      assignedParishId: (json['assignedParishId'] ?? json['assigned_parish_id']) as String?,
      assignedFollowupUserId: (json['assignedFollowupUserId'] ?? json['assigned_followup_user_id']) as String?,
      clientUuid: (json['clientUuid'] ?? json['client_uuid']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (fullName != null) map['fullName'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (gender != null) map['gender'] = gender;
    if (ageRange != null) map['ageRange'] = ageRange;
    if (address != null) map['address'] = address;
    if (decisionDate != null) map['decisionDate'] = decisionDate;
    if (language != null) map['language'] = language;
    if (notes != null) map['notes'] = notes;
    if (consentGiven != null) map['consentGiven'] = consentGiven;
    if (ownerOrgUnitId != null) map['ownerOrgUnitId'] = ownerOrgUnitId;
    if (assignedParishId != null) map['assignedParishId'] = assignedParishId;
    if (assignedFollowupUserId != null) map['assignedFollowupUserId'] = assignedFollowupUserId;
    if (clientUuid != null) map['clientUuid'] = clientUuid;
    return map;
  }

  CreateConvertDto copyWith({
    String? fullName,
    String? phone,
    String? gender,
    String? ageRange,
    String? address,
    String? decisionDate,
    String? language,
    String? notes,
    bool? consentGiven,
    String? ownerOrgUnitId,
    String? assignedParishId,
    String? assignedFollowupUserId,
    String? clientUuid,
  }) {
    return CreateConvertDto(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
      ageRange: ageRange ?? this.ageRange,
      address: address ?? this.address,
      decisionDate: decisionDate ?? this.decisionDate,
      language: language ?? this.language,
      notes: notes ?? this.notes,
      consentGiven: consentGiven ?? this.consentGiven,
      ownerOrgUnitId: ownerOrgUnitId ?? this.ownerOrgUnitId,
      assignedParishId: assignedParishId ?? this.assignedParishId,
      assignedFollowupUserId: assignedFollowupUserId ?? this.assignedFollowupUserId,
      clientUuid: clientUuid ?? this.clientUuid,
    );
  }

  static List<CreateConvertDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CreateConvertDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CreateMemberDto` from the OpenAPI schema.
class CreateMemberDto {
  final String fullName;
  final String? phone;
  final String? email;
  final String? gender;
  final String? dateOfBirth;
  final String? address;
  final String? maritalStatus;
  final String? department;
  final String? dateJoined;
  final String orgUnitId;
  final String? clientUuid;

  const CreateMemberDto({
    required this.fullName,
    this.phone,
    this.email,
    this.gender,
    this.dateOfBirth,
    this.address,
    this.maritalStatus,
    this.department,
    this.dateJoined,
    required this.orgUnitId,
    this.clientUuid,
  });

  factory CreateMemberDto.fromJson(Map<String, dynamic> json) {
    return CreateMemberDto(
      fullName: (json['fullName'] ?? json['full_name']) as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      gender: json['gender'] as String?,
      dateOfBirth: (json['dateOfBirth'] ?? json['date_of_birth']) as String?,
      address: json['address'] as String?,
      maritalStatus: (json['maritalStatus'] ?? json['marital_status']) as String?,
      department: json['department'] as String?,
      dateJoined: (json['dateJoined'] ?? json['date_joined']) as String?,
      orgUnitId: (json['orgUnitId'] ?? json['org_unit_id']) as String,
      clientUuid: (json['clientUuid'] ?? json['client_uuid']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (fullName != null) map['fullName'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (gender != null) map['gender'] = gender;
    if (dateOfBirth != null) map['dateOfBirth'] = dateOfBirth;
    if (address != null) map['address'] = address;
    if (maritalStatus != null) map['maritalStatus'] = maritalStatus;
    if (department != null) map['department'] = department;
    if (dateJoined != null) map['dateJoined'] = dateJoined;
    if (orgUnitId != null) map['orgUnitId'] = orgUnitId;
    if (clientUuid != null) map['clientUuid'] = clientUuid;
    return map;
  }

  CreateMemberDto copyWith({
    String? fullName,
    String? phone,
    String? email,
    String? gender,
    String? dateOfBirth,
    String? address,
    String? maritalStatus,
    String? department,
    String? dateJoined,
    String? orgUnitId,
    String? clientUuid,
  }) {
    return CreateMemberDto(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      address: address ?? this.address,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      department: department ?? this.department,
      dateJoined: dateJoined ?? this.dateJoined,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      clientUuid: clientUuid ?? this.clientUuid,
    );
  }

  static List<CreateMemberDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CreateMemberDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CreateOrgUnitDto` from the OpenAPI schema.
class CreateOrgUnitDto {
  final String level;
  final String name;
  final String? code;
  final String? parentId;
  final String? address;
  final double? lat;
  final double? lng;
  final String? leaderName;
  final String? leaderPhone;

  const CreateOrgUnitDto({
    required this.level,
    required this.name,
    this.code,
    this.parentId,
    this.address,
    this.lat,
    this.lng,
    this.leaderName,
    this.leaderPhone,
  });

  factory CreateOrgUnitDto.fromJson(Map<String, dynamic> json) {
    return CreateOrgUnitDto(
      level: json['level'] as String,
      name: json['name'] as String,
      code: json['code'] as String?,
      parentId: (json['parentId'] ?? json['parent_id']) as String?,
      address: json['address'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      leaderName: (json['leaderName'] ?? json['leader_name']) as String?,
      leaderPhone: (json['leaderPhone'] ?? json['leader_phone']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (level != null) map['level'] = level;
    if (name != null) map['name'] = name;
    if (code != null) map['code'] = code;
    if (parentId != null) map['parentId'] = parentId;
    if (address != null) map['address'] = address;
    if (lat != null) map['lat'] = lat;
    if (lng != null) map['lng'] = lng;
    if (leaderName != null) map['leaderName'] = leaderName;
    if (leaderPhone != null) map['leaderPhone'] = leaderPhone;
    return map;
  }

  CreateOrgUnitDto copyWith({
    String? level,
    String? name,
    String? code,
    String? parentId,
    String? address,
    double? lat,
    double? lng,
    String? leaderName,
    String? leaderPhone,
  }) {
    return CreateOrgUnitDto(
      level: level ?? this.level,
      name: name ?? this.name,
      code: code ?? this.code,
      parentId: parentId ?? this.parentId,
      address: address ?? this.address,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      leaderName: leaderName ?? this.leaderName,
      leaderPhone: leaderPhone ?? this.leaderPhone,
    );
  }

  static List<CreateOrgUnitDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CreateOrgUnitDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CreateUserDto` from the OpenAPI schema.
class CreateUserDto {
  final String name;
  final String? phone;
  final String? email;
  final String role;
  final String? orgUnitId;
  final String? language;
  final String? password;

  const CreateUserDto({
    required this.name,
    this.phone,
    this.email,
    required this.role,
    this.orgUnitId,
    this.language,
    this.password,
  });

  factory CreateUserDto.fromJson(Map<String, dynamic> json) {
    return CreateUserDto(
      name: json['name'] as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      role: json['role'] as String,
      orgUnitId: (json['orgUnitId'] ?? json['org_unit_id']) as String?,
      language: json['language'] as String?,
      password: json['password'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (name != null) map['name'] = name;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (role != null) map['role'] = role;
    if (orgUnitId != null) map['orgUnitId'] = orgUnitId;
    if (language != null) map['language'] = language;
    if (password != null) map['password'] = password;
    return map;
  }

  CreateUserDto copyWith({
    String? name,
    String? phone,
    String? email,
    String? role,
    String? orgUnitId,
    String? language,
    String? password,
  }) {
    return CreateUserDto(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      role: role ?? this.role,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      language: language ?? this.language,
      password: password ?? this.password,
    );
  }

  static List<CreateUserDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CreateUserDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `HealthModel` from the OpenAPI schema.
class HealthModel {
  final String status;
  final String service;
  final String version;
  final String database;
  final bool schema;
  final String timestamp;

  const HealthModel({
    required this.status,
    required this.service,
    required this.version,
    required this.database,
    required this.schema,
    required this.timestamp,
  });

  factory HealthModel.fromJson(Map<String, dynamic> json) {
    return HealthModel(
      status: json['status'] as String,
      service: json['service'] as String,
      version: json['version'] as String,
      database: json['database'] as String,
      schema: json['schema'] as bool,
      timestamp: json['timestamp'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (status != null) map['status'] = status;
    if (service != null) map['service'] = service;
    if (version != null) map['version'] = version;
    if (database != null) map['database'] = database;
    if (schema != null) map['schema'] = schema;
    if (timestamp != null) map['timestamp'] = timestamp;
    return map;
  }

  HealthModel copyWith({
    String? status,
    String? service,
    String? version,
    String? database,
    bool? schema,
    String? timestamp,
  }) {
    return HealthModel(
      status: status ?? this.status,
      service: service ?? this.service,
      version: version ?? this.version,
      database: database ?? this.database,
      schema: schema ?? this.schema,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  static List<HealthModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => HealthModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `MemberModel` from the OpenAPI schema.
class MemberModel {
  final String id;
  final String fullName;
  final String? phone;
  final String? email;
  final String? gender;
  final String? dateOfBirth;
  final String? address;
  final String? maritalStatus;
  final String? department;
  final String? dateJoined;
  final String orgUnitId;
  final String? ownerUnitName;
  final bool isActive;
  final String createdAt;

  const MemberModel({
    required this.id,
    required this.fullName,
    this.phone,
    this.email,
    this.gender,
    this.dateOfBirth,
    this.address,
    this.maritalStatus,
    this.department,
    this.dateJoined,
    required this.orgUnitId,
    this.ownerUnitName,
    required this.isActive,
    required this.createdAt,
  });

  factory MemberModel.fromJson(Map<String, dynamic> json) {
    return MemberModel(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      gender: json['gender'] as String?,
      dateOfBirth: json['date_of_birth'] as String?,
      address: json['address'] as String?,
      maritalStatus: json['marital_status'] as String?,
      department: json['department'] as String?,
      dateJoined: json['date_joined'] as String?,
      orgUnitId: json['org_unit_id'] as String,
      ownerUnitName: json['owner_unit_name'] as String?,
      isActive: json['is_active'] as bool,
      createdAt: json['created_at'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (fullName != null) map['full_name'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (gender != null) map['gender'] = gender;
    if (dateOfBirth != null) map['date_of_birth'] = dateOfBirth;
    if (address != null) map['address'] = address;
    if (maritalStatus != null) map['marital_status'] = maritalStatus;
    if (department != null) map['department'] = department;
    if (dateJoined != null) map['date_joined'] = dateJoined;
    if (orgUnitId != null) map['org_unit_id'] = orgUnitId;
    if (ownerUnitName != null) map['owner_unit_name'] = ownerUnitName;
    if (isActive != null) map['is_active'] = isActive;
    if (createdAt != null) map['created_at'] = createdAt;
    return map;
  }

  MemberModel copyWith({
    String? id,
    String? fullName,
    String? phone,
    String? email,
    String? gender,
    String? dateOfBirth,
    String? address,
    String? maritalStatus,
    String? department,
    String? dateJoined,
    String? orgUnitId,
    String? ownerUnitName,
    bool? isActive,
    String? createdAt,
  }) {
    return MemberModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      address: address ?? this.address,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      department: department ?? this.department,
      dateJoined: dateJoined ?? this.dateJoined,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      ownerUnitName: ownerUnitName ?? this.ownerUnitName,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static List<MemberModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => MemberModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `MemberPageModel` from the OpenAPI schema.
class MemberPageModel {
  final int page;
  final int pageSize;
  final double total;
  final List<MemberModel> data;

  const MemberPageModel({
    required this.page,
    required this.pageSize,
    required this.total,
    required this.data,
  });

  factory MemberPageModel.fromJson(Map<String, dynamic> json) {
    return MemberPageModel(
      page: (json['page'] as num).toInt(),
      pageSize: (json['pageSize'] as num).toInt(),
      total: (json['total'] as num).toDouble(),
      data: (json['data'] as List<dynamic>).map((e) => MemberModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (page != null) map['page'] = page;
    if (pageSize != null) map['pageSize'] = pageSize;
    if (total != null) map['total'] = total;
    if (data != null) map['data'] = data!.map((e) => e.toJson()).toList();
    return map;
  }

  MemberPageModel copyWith({
    int? page,
    int? pageSize,
    double? total,
    List<MemberModel>? data,
  }) {
    return MemberPageModel(
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      total: total ?? this.total,
      data: data ?? this.data,
    );
  }

  static List<MemberPageModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => MemberPageModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `MoveOrgUnitDto` from the OpenAPI schema.
class MoveOrgUnitDto {
  final String parentId;

  const MoveOrgUnitDto({
    required this.parentId,
  });

  factory MoveOrgUnitDto.fromJson(Map<String, dynamic> json) {
    return MoveOrgUnitDto(
      parentId: (json['parentId'] ?? json['parent_id']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (parentId != null) map['parentId'] = parentId;
    return map;
  }

  MoveOrgUnitDto copyWith({
    String? parentId,
  }) {
    return MoveOrgUnitDto(
      parentId: parentId ?? this.parentId,
    );
  }

  static List<MoveOrgUnitDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => MoveOrgUnitDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `OTPRequestedModel` from the OpenAPI schema.
class OTPRequestedModel {
  final bool sent;
  final double expiresInSeconds;

  const OTPRequestedModel({
    required this.sent,
    required this.expiresInSeconds,
  });

  factory OTPRequestedModel.fromJson(Map<String, dynamic> json) {
    return OTPRequestedModel(
      sent: json['sent'] as bool,
      expiresInSeconds: (json['expiresInSeconds'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (sent != null) map['sent'] = sent;
    if (expiresInSeconds != null) map['expiresInSeconds'] = expiresInSeconds;
    return map;
  }

  OTPRequestedModel copyWith({
    bool? sent,
    double? expiresInSeconds,
  }) {
    return OTPRequestedModel(
      sent: sent ?? this.sent,
      expiresInSeconds: expiresInSeconds ?? this.expiresInSeconds,
    );
  }

  static List<OTPRequestedModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => OTPRequestedModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `OrgUnitModel` from the OpenAPI schema.
class OrgUnitModel {
  final String id;
  final String? parentId;
  final String level;
  final String name;
  final String? code;
  final String path;
  final String? address;
  final double? lat;
  final double? lng;
  final String? leaderName;
  final String? leaderPhone;
  final bool isActive;

  const OrgUnitModel({
    required this.id,
    this.parentId,
    required this.level,
    required this.name,
    this.code,
    required this.path,
    this.address,
    this.lat,
    this.lng,
    this.leaderName,
    this.leaderPhone,
    required this.isActive,
  });

  factory OrgUnitModel.fromJson(Map<String, dynamic> json) {
    return OrgUnitModel(
      id: json['id'] as String,
      parentId: json['parent_id'] as String?,
      level: json['level'] as String,
      name: json['name'] as String,
      code: json['code'] as String?,
      path: json['path'] as String,
      address: json['address'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      leaderName: json['leader_name'] as String?,
      leaderPhone: json['leader_phone'] as String?,
      isActive: json['is_active'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (parentId != null) map['parent_id'] = parentId;
    if (level != null) map['level'] = level;
    if (name != null) map['name'] = name;
    if (code != null) map['code'] = code;
    if (path != null) map['path'] = path;
    if (address != null) map['address'] = address;
    if (lat != null) map['lat'] = lat;
    if (lng != null) map['lng'] = lng;
    if (leaderName != null) map['leader_name'] = leaderName;
    if (leaderPhone != null) map['leader_phone'] = leaderPhone;
    if (isActive != null) map['is_active'] = isActive;
    return map;
  }

  OrgUnitModel copyWith({
    String? id,
    String? parentId,
    String? level,
    String? name,
    String? code,
    String? path,
    String? address,
    double? lat,
    double? lng,
    String? leaderName,
    String? leaderPhone,
    bool? isActive,
  }) {
    return OrgUnitModel(
      id: id ?? this.id,
      parentId: parentId ?? this.parentId,
      level: level ?? this.level,
      name: name ?? this.name,
      code: code ?? this.code,
      path: path ?? this.path,
      address: address ?? this.address,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      leaderName: leaderName ?? this.leaderName,
      leaderPhone: leaderPhone ?? this.leaderPhone,
      isActive: isActive ?? this.isActive,
    );
  }

  static List<OrgUnitModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => OrgUnitModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `PasswordLoginDto` from the OpenAPI schema.
class PasswordLoginDto {
  final String email;
  final String password;

  const PasswordLoginDto({
    required this.email,
    required this.password,
  });

  factory PasswordLoginDto.fromJson(Map<String, dynamic> json) {
    return PasswordLoginDto(
      email: json['email'] as String,
      password: json['password'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (email != null) map['email'] = email;
    if (password != null) map['password'] = password;
    return map;
  }

  PasswordLoginDto copyWith({
    String? email,
    String? password,
  }) {
    return PasswordLoginDto(
      email: email ?? this.email,
      password: password ?? this.password,
    );
  }

  static List<PasswordLoginDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => PasswordLoginDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `PromoteConvertDto` from the OpenAPI schema.
class PromoteConvertDto {
  final String? department;
  final String? maritalStatus;

  const PromoteConvertDto({
    this.department,
    this.maritalStatus,
  });

  factory PromoteConvertDto.fromJson(Map<String, dynamic> json) {
    return PromoteConvertDto(
      department: json['department'] as String?,
      maritalStatus: (json['maritalStatus'] ?? json['marital_status']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (department != null) map['department'] = department;
    if (maritalStatus != null) map['maritalStatus'] = maritalStatus;
    return map;
  }

  PromoteConvertDto copyWith({
    String? department,
    String? maritalStatus,
  }) {
    return PromoteConvertDto(
      department: department ?? this.department,
      maritalStatus: maritalStatus ?? this.maritalStatus,
    );
  }

  static List<PromoteConvertDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => PromoteConvertDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `PromotionResultModel` from the OpenAPI schema.
class PromotionResultModel {
  final String id;
  final String fullName;
  final String orgUnitId;
  final String? promotedFromConvertId;

  const PromotionResultModel({
    required this.id,
    required this.fullName,
    required this.orgUnitId,
    this.promotedFromConvertId,
  });

  factory PromotionResultModel.fromJson(Map<String, dynamic> json) {
    return PromotionResultModel(
      id: json['id'] as String,
      fullName: json['full_name'] as String,
      orgUnitId: json['org_unit_id'] as String,
      promotedFromConvertId: json['promoted_from_convert_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (fullName != null) map['full_name'] = fullName;
    if (orgUnitId != null) map['org_unit_id'] = orgUnitId;
    if (promotedFromConvertId != null) map['promoted_from_convert_id'] = promotedFromConvertId;
    return map;
  }

  PromotionResultModel copyWith({
    String? id,
    String? fullName,
    String? orgUnitId,
    String? promotedFromConvertId,
  }) {
    return PromotionResultModel(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      promotedFromConvertId: promotedFromConvertId ?? this.promotedFromConvertId,
    );
  }

  static List<PromotionResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => PromotionResultModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `RefreshDto` from the OpenAPI schema.
class RefreshDto {
  final String refreshToken;

  const RefreshDto({
    required this.refreshToken,
  });

  factory RefreshDto.fromJson(Map<String, dynamic> json) {
    return RefreshDto(
      refreshToken: json['refreshToken'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (refreshToken != null) map['refreshToken'] = refreshToken;
    return map;
  }

  RefreshDto copyWith({
    String? refreshToken,
  }) {
    return RefreshDto(
      refreshToken: refreshToken ?? this.refreshToken,
    );
  }

  static List<RefreshDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RefreshDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `RegionChartModel` from the OpenAPI schema.
class RegionChartModel {
  final String regionId;
  final String name;
  final String countryName;
  final int totalConverts;

  const RegionChartModel({
    required this.regionId,
    required this.name,
    required this.countryName,
    required this.totalConverts,
  });

  factory RegionChartModel.fromJson(Map<String, dynamic> json) {
    return RegionChartModel(
      regionId: json['regionId'] as String,
      name: json['name'] as String,
      countryName: json['countryName'] as String,
      totalConverts: (json['totalConverts'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (regionId != null) map['regionId'] = regionId;
    if (name != null) map['name'] = name;
    if (countryName != null) map['countryName'] = countryName;
    if (totalConverts != null) map['totalConverts'] = totalConverts;
    return map;
  }

  RegionChartModel copyWith({
    String? regionId,
    String? name,
    String? countryName,
    int? totalConverts,
  }) {
    return RegionChartModel(
      regionId: regionId ?? this.regionId,
      name: name ?? this.name,
      countryName: countryName ?? this.countryName,
      totalConverts: totalConverts ?? this.totalConverts,
    );
  }

  static List<RegionChartModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RegionChartModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `RegionRollupModel` from the OpenAPI schema.
class RegionRollupModel {
  final String regionId;
  final String name;
  final int provinceCount;
  final int directConverts;
  final int totalConverts;
  final int totalMembers;

  const RegionRollupModel({
    required this.regionId,
    required this.name,
    required this.provinceCount,
    required this.directConverts,
    required this.totalConverts,
    required this.totalMembers,
  });

  factory RegionRollupModel.fromJson(Map<String, dynamic> json) {
    return RegionRollupModel(
      regionId: json['regionId'] as String,
      name: json['name'] as String,
      provinceCount: (json['provinceCount'] as num).toInt(),
      directConverts: (json['directConverts'] as num).toInt(),
      totalConverts: (json['totalConverts'] as num).toInt(),
      totalMembers: (json['totalMembers'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (regionId != null) map['regionId'] = regionId;
    if (name != null) map['name'] = name;
    if (provinceCount != null) map['provinceCount'] = provinceCount;
    if (directConverts != null) map['directConverts'] = directConverts;
    if (totalConverts != null) map['totalConverts'] = totalConverts;
    if (totalMembers != null) map['totalMembers'] = totalMembers;
    return map;
  }

  RegionRollupModel copyWith({
    String? regionId,
    String? name,
    int? provinceCount,
    int? directConverts,
    int? totalConverts,
    int? totalMembers,
  }) {
    return RegionRollupModel(
      regionId: regionId ?? this.regionId,
      name: name ?? this.name,
      provinceCount: provinceCount ?? this.provinceCount,
      directConverts: directConverts ?? this.directConverts,
      totalConverts: totalConverts ?? this.totalConverts,
      totalMembers: totalMembers ?? this.totalMembers,
    );
  }

  static List<RegionRollupModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RegionRollupModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `RequestOtpDto` from the OpenAPI schema.
class RequestOtpDto {
  final String phone;

  const RequestOtpDto({
    required this.phone,
  });

  factory RequestOtpDto.fromJson(Map<String, dynamic> json) {
    return RequestOtpDto(
      phone: json['phone'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (phone != null) map['phone'] = phone;
    return map;
  }

  RequestOtpDto copyWith({
    String? phone,
  }) {
    return RequestOtpDto(
      phone: phone ?? this.phone,
    );
  }

  static List<RequestOtpDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RequestOtpDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `SessionUserModel` from the OpenAPI schema.
class SessionUserModel {
  final String id;
  final String name;
  final String? phone;
  final String? email;
  final String role;
  final String? orgUnitId;

  const SessionUserModel({
    required this.id,
    required this.name,
    this.phone,
    this.email,
    required this.role,
    this.orgUnitId,
  });

  factory SessionUserModel.fromJson(Map<String, dynamic> json) {
    return SessionUserModel(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      role: json['role'] as String,
      orgUnitId: json['orgUnitId'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (name != null) map['name'] = name;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (role != null) map['role'] = role;
    if (orgUnitId != null) map['orgUnitId'] = orgUnitId;
    return map;
  }

  SessionUserModel copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? role,
    String? orgUnitId,
  }) {
    return SessionUserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      role: role ?? this.role,
      orgUnitId: orgUnitId ?? this.orgUnitId,
    );
  }

  static List<SessionUserModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SessionUserModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `StageHistoryModel` from the OpenAPI schema.
class StageHistoryModel {
  final String id;
  final String fromStage;
  final String toStage;
  final String? note;
  final String changedAt;

  const StageHistoryModel({
    required this.id,
    required this.fromStage,
    required this.toStage,
    this.note,
    required this.changedAt,
  });

  factory StageHistoryModel.fromJson(Map<String, dynamic> json) {
    return StageHistoryModel(
      id: json['id'] as String,
      fromStage: json['from_stage'] as String,
      toStage: json['to_stage'] as String,
      note: json['note'] as String?,
      changedAt: json['changed_at'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (fromStage != null) map['from_stage'] = fromStage;
    if (toStage != null) map['to_stage'] = toStage;
    if (note != null) map['note'] = note;
    if (changedAt != null) map['changed_at'] = changedAt;
    return map;
  }

  StageHistoryModel copyWith({
    String? id,
    String? fromStage,
    String? toStage,
    String? note,
    String? changedAt,
  }) {
    return StageHistoryModel(
      id: id ?? this.id,
      fromStage: fromStage ?? this.fromStage,
      toStage: toStage ?? this.toStage,
      note: note ?? this.note,
      changedAt: changedAt ?? this.changedAt,
    );
  }

  static List<StageHistoryModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => StageHistoryModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `StageTotal` from the OpenAPI schema.
class StageTotal {
  final String stage;
  final int count;

  const StageTotal({
    required this.stage,
    required this.count,
  });

  factory StageTotal.fromJson(Map<String, dynamic> json) {
    return StageTotal(
      stage: json['stage'] as String,
      count: (json['count'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (stage != null) map['stage'] = stage;
    if (count != null) map['count'] = count;
    return map;
  }

  StageTotal copyWith({
    String? stage,
    int? count,
  }) {
    return StageTotal(
      stage: stage ?? this.stage,
      count: count ?? this.count,
    );
  }

  static List<StageTotal> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => StageTotal.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `TokenPairModel` from the OpenAPI schema.
class TokenPairModel {
  final String accessToken;
  final String refreshToken;
  final int expiresIn;

  const TokenPairModel({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
  });

  factory TokenPairModel.fromJson(Map<String, dynamic> json) {
    return TokenPairModel(
      accessToken: json['accessToken'] as String,
      refreshToken: json['refreshToken'] as String,
      expiresIn: (json['expiresIn'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (accessToken != null) map['accessToken'] = accessToken;
    if (refreshToken != null) map['refreshToken'] = refreshToken;
    if (expiresIn != null) map['expiresIn'] = expiresIn;
    return map;
  }

  TokenPairModel copyWith({
    String? accessToken,
    String? refreshToken,
    int? expiresIn,
  }) {
    return TokenPairModel(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresIn: expiresIn ?? this.expiresIn,
    );
  }

  static List<TokenPairModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => TokenPairModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UnitStatsModel` from the OpenAPI schema.
class UnitStatsModel {
  final String unitId;
  final String level;
  final String name;
  final String path;
  final double directConverts;
  final double totalConverts;
  final int directMembers;
  final int totalMembers;
  final Map<String, dynamic>? byStage;

  const UnitStatsModel({
    required this.unitId,
    required this.level,
    required this.name,
    required this.path,
    required this.directConverts,
    required this.totalConverts,
    required this.directMembers,
    required this.totalMembers,
    this.byStage,
  });

  factory UnitStatsModel.fromJson(Map<String, dynamic> json) {
    return UnitStatsModel(
      unitId: json['unitId'] as String,
      level: json['level'] as String,
      name: json['name'] as String,
      path: json['path'] as String,
      directConverts: (json['directConverts'] as num).toDouble(),
      totalConverts: (json['totalConverts'] as num).toDouble(),
      directMembers: (json['directMembers'] as num).toInt(),
      totalMembers: (json['totalMembers'] as num).toInt(),
      byStage: json['byStage'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (unitId != null) map['unitId'] = unitId;
    if (level != null) map['level'] = level;
    if (name != null) map['name'] = name;
    if (path != null) map['path'] = path;
    if (directConverts != null) map['directConverts'] = directConverts;
    if (totalConverts != null) map['totalConverts'] = totalConverts;
    if (directMembers != null) map['directMembers'] = directMembers;
    if (totalMembers != null) map['totalMembers'] = totalMembers;
    if (byStage != null) map['byStage'] = byStage;
    return map;
  }

  UnitStatsModel copyWith({
    String? unitId,
    String? level,
    String? name,
    String? path,
    double? directConverts,
    double? totalConverts,
    int? directMembers,
    int? totalMembers,
    Map<String, dynamic>? byStage,
  }) {
    return UnitStatsModel(
      unitId: unitId ?? this.unitId,
      level: level ?? this.level,
      name: name ?? this.name,
      path: path ?? this.path,
      directConverts: directConverts ?? this.directConverts,
      totalConverts: totalConverts ?? this.totalConverts,
      directMembers: directMembers ?? this.directMembers,
      totalMembers: totalMembers ?? this.totalMembers,
      byStage: byStage ?? this.byStage,
    );
  }

  static List<UnitStatsModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UnitStatsModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UpdateConvertDto` from the OpenAPI schema.
class UpdateConvertDto {
  final String? fullName;
  final String? phone;
  final String? gender;
  final String? ageRange;
  final String? address;
  final String? decisionDate;
  final String? language;
  final String? notes;
  final bool? consentGiven;
  final String? ownerOrgUnitId;
  final String? assignedParishId;
  final String? assignedFollowupUserId;
  final String? clientUuid;
  final String? stage;
  final String? status;

  const UpdateConvertDto({
    this.fullName,
    this.phone,
    this.gender,
    this.ageRange,
    this.address,
    this.decisionDate,
    this.language,
    this.notes,
    this.consentGiven,
    this.ownerOrgUnitId,
    this.assignedParishId,
    this.assignedFollowupUserId,
    this.clientUuid,
    this.stage,
    this.status,
  });

  factory UpdateConvertDto.fromJson(Map<String, dynamic> json) {
    return UpdateConvertDto(
      fullName: (json['fullName'] ?? json['full_name']) as String?,
      phone: json['phone'] as String?,
      gender: json['gender'] as String?,
      ageRange: (json['ageRange'] ?? json['age_range']) as String?,
      address: json['address'] as String?,
      decisionDate: (json['decisionDate'] ?? json['decision_date']) as String?,
      language: json['language'] as String?,
      notes: json['notes'] as String?,
      consentGiven: (json['consentGiven'] ?? json['consent_given']) as bool?,
      ownerOrgUnitId: (json['ownerOrgUnitId'] ?? json['owner_org_unit_id']) as String?,
      assignedParishId: (json['assignedParishId'] ?? json['assigned_parish_id']) as String?,
      assignedFollowupUserId: (json['assignedFollowupUserId'] ?? json['assigned_followup_user_id']) as String?,
      clientUuid: (json['clientUuid'] ?? json['client_uuid']) as String?,
      stage: json['stage'] as String?,
      status: json['status'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (fullName != null) map['fullName'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (gender != null) map['gender'] = gender;
    if (ageRange != null) map['ageRange'] = ageRange;
    if (address != null) map['address'] = address;
    if (decisionDate != null) map['decisionDate'] = decisionDate;
    if (language != null) map['language'] = language;
    if (notes != null) map['notes'] = notes;
    if (stage != null) map['stage'] = stage;
    if (status != null) map['status'] = status;
    return map;
  }

  UpdateConvertDto copyWith({
    String? fullName,
    String? phone,
    String? gender,
    String? ageRange,
    String? address,
    String? decisionDate,
    String? language,
    String? notes,
    bool? consentGiven,
    String? ownerOrgUnitId,
    String? assignedParishId,
    String? assignedFollowupUserId,
    String? clientUuid,
    String? stage,
    String? status,
  }) {
    return UpdateConvertDto(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
      ageRange: ageRange ?? this.ageRange,
      address: address ?? this.address,
      decisionDate: decisionDate ?? this.decisionDate,
      language: language ?? this.language,
      notes: notes ?? this.notes,
      consentGiven: consentGiven ?? this.consentGiven,
      ownerOrgUnitId: ownerOrgUnitId ?? this.ownerOrgUnitId,
      assignedParishId: assignedParishId ?? this.assignedParishId,
      assignedFollowupUserId: assignedFollowupUserId ?? this.assignedFollowupUserId,
      clientUuid: clientUuid ?? this.clientUuid,
      stage: stage ?? this.stage,
      status: status ?? this.status,
    );
  }

  static List<UpdateConvertDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UpdateConvertDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UpdateMemberDto` from the OpenAPI schema.
class UpdateMemberDto {
  final String? fullName;
  final String? phone;
  final String? email;
  final String? gender;
  final String? dateOfBirth;
  final String? address;
  final String? maritalStatus;
  final String? department;
  final String? dateJoined;
  final String? orgUnitId;
  final String? clientUuid;
  final bool? isActive;

  const UpdateMemberDto({
    this.fullName,
    this.phone,
    this.email,
    this.gender,
    this.dateOfBirth,
    this.address,
    this.maritalStatus,
    this.department,
    this.dateJoined,
    this.orgUnitId,
    this.clientUuid,
    this.isActive,
  });

  factory UpdateMemberDto.fromJson(Map<String, dynamic> json) {
    return UpdateMemberDto(
      fullName: (json['fullName'] ?? json['full_name']) as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      gender: json['gender'] as String?,
      dateOfBirth: (json['dateOfBirth'] ?? json['date_of_birth']) as String?,
      address: json['address'] as String?,
      maritalStatus: (json['maritalStatus'] ?? json['marital_status']) as String?,
      department: json['department'] as String?,
      dateJoined: (json['dateJoined'] ?? json['date_joined']) as String?,
      orgUnitId: (json['orgUnitId'] ?? json['org_unit_id']) as String?,
      clientUuid: (json['clientUuid'] ?? json['client_uuid']) as String?,
      isActive: (json['isActive'] ?? json['is_active']) as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (fullName != null) map['fullName'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (gender != null) map['gender'] = gender;
    if (dateOfBirth != null) map['dateOfBirth'] = dateOfBirth;
    if (address != null) map['address'] = address;
    if (maritalStatus != null) map['maritalStatus'] = maritalStatus;
    if (department != null) map['department'] = department;
    if (dateJoined != null) map['dateJoined'] = dateJoined;
    if (isActive != null) map['isActive'] = isActive;
    return map;
  }

  UpdateMemberDto copyWith({
    String? fullName,
    String? phone,
    String? email,
    String? gender,
    String? dateOfBirth,
    String? address,
    String? maritalStatus,
    String? department,
    String? dateJoined,
    String? orgUnitId,
    String? clientUuid,
    bool? isActive,
  }) {
    return UpdateMemberDto(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      gender: gender ?? this.gender,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      address: address ?? this.address,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      department: department ?? this.department,
      dateJoined: dateJoined ?? this.dateJoined,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      clientUuid: clientUuid ?? this.clientUuid,
      isActive: isActive ?? this.isActive,
    );
  }

  static List<UpdateMemberDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UpdateMemberDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UpdateOrgUnitDto` from the OpenAPI schema.
class UpdateOrgUnitDto {
  final String? level;
  final String? name;
  final String? code;
  final String? parentId;
  final String? address;
  final double? lat;
  final double? lng;
  final String? leaderName;
  final String? leaderPhone;
  final bool? isActive;

  const UpdateOrgUnitDto({
    this.level,
    this.name,
    this.code,
    this.parentId,
    this.address,
    this.lat,
    this.lng,
    this.leaderName,
    this.leaderPhone,
    this.isActive,
  });

  factory UpdateOrgUnitDto.fromJson(Map<String, dynamic> json) {
    return UpdateOrgUnitDto(
      level: json['level'] as String?,
      name: json['name'] as String?,
      code: json['code'] as String?,
      parentId: (json['parentId'] ?? json['parent_id']) as String?,
      address: json['address'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      leaderName: (json['leaderName'] ?? json['leader_name']) as String?,
      leaderPhone: (json['leaderPhone'] ?? json['leader_phone']) as String?,
      isActive: (json['isActive'] ?? json['is_active']) as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (name != null) map['name'] = name;
    if (code != null) map['code'] = code;
    if (address != null) map['address'] = address;
    if (lat != null) map['lat'] = lat;
    if (lng != null) map['lng'] = lng;
    if (leaderName != null) map['leaderName'] = leaderName;
    if (leaderPhone != null) map['leaderPhone'] = leaderPhone;
    if (isActive != null) map['isActive'] = isActive;
    return map;
  }

  UpdateOrgUnitDto copyWith({
    String? level,
    String? name,
    String? code,
    String? parentId,
    String? address,
    double? lat,
    double? lng,
    String? leaderName,
    String? leaderPhone,
    bool? isActive,
  }) {
    return UpdateOrgUnitDto(
      level: level ?? this.level,
      name: name ?? this.name,
      code: code ?? this.code,
      parentId: parentId ?? this.parentId,
      address: address ?? this.address,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      leaderName: leaderName ?? this.leaderName,
      leaderPhone: leaderPhone ?? this.leaderPhone,
      isActive: isActive ?? this.isActive,
    );
  }

  static List<UpdateOrgUnitDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UpdateOrgUnitDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UpdateUserDto` from the OpenAPI schema.
class UpdateUserDto {
  final String? name;
  final String? phone;
  final String? email;
  final String? role;
  final String? orgUnitId;
  final String? language;
  final String? password;
  final bool? isActive;

  const UpdateUserDto({
    this.name,
    this.phone,
    this.email,
    this.role,
    this.orgUnitId,
    this.language,
    this.password,
    this.isActive,
  });

  factory UpdateUserDto.fromJson(Map<String, dynamic> json) {
    return UpdateUserDto(
      name: json['name'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      role: json['role'] as String?,
      orgUnitId: (json['orgUnitId'] ?? json['org_unit_id']) as String?,
      language: json['language'] as String?,
      password: json['password'] as String?,
      isActive: (json['isActive'] ?? json['is_active']) as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (name != null) map['name'] = name;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (role != null) map['role'] = role;
    if (orgUnitId != null) map['orgUnitId'] = orgUnitId;
    if (language != null) map['language'] = language;
    if (password != null) map['password'] = password;
    if (isActive != null) map['isActive'] = isActive;
    return map;
  }

  UpdateUserDto copyWith({
    String? name,
    String? phone,
    String? email,
    String? role,
    String? orgUnitId,
    String? language,
    String? password,
    bool? isActive,
  }) {
    return UpdateUserDto(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      role: role ?? this.role,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      language: language ?? this.language,
      password: password ?? this.password,
      isActive: isActive ?? this.isActive,
    );
  }

  static List<UpdateUserDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UpdateUserDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UserModel` from the OpenAPI schema.
class UserModel {
  final String id;
  final String name;
  final String? phone;
  final String? email;
  final String role;
  final String? orgUnitId;
  final String? language;
  final bool isActive;
  final String? lastLoginAt;
  final String createdAt;

  const UserModel({
    required this.id,
    required this.name,
    this.phone,
    this.email,
    required this.role,
    this.orgUnitId,
    this.language,
    required this.isActive,
    this.lastLoginAt,
    required this.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      role: json['role'] as String,
      orgUnitId: json['org_unit_id'] as String?,
      language: json['language'] as String?,
      isActive: json['is_active'] as bool,
      lastLoginAt: json['last_login_at'] as String?,
      createdAt: json['created_at'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (id != null) map['id'] = id;
    if (name != null) map['name'] = name;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (role != null) map['role'] = role;
    if (orgUnitId != null) map['org_unit_id'] = orgUnitId;
    if (language != null) map['language'] = language;
    if (isActive != null) map['is_active'] = isActive;
    if (lastLoginAt != null) map['last_login_at'] = lastLoginAt;
    if (createdAt != null) map['created_at'] = createdAt;
    return map;
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? role,
    String? orgUnitId,
    String? language,
    bool? isActive,
    String? lastLoginAt,
    String? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      role: role ?? this.role,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      language: language ?? this.language,
      isActive: isActive ?? this.isActive,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static List<UserModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `VerifyCacheModel` from the OpenAPI schema.
class VerifyCacheModel {
  final UnitStatsModel live;
  final Map<String, dynamic>? cached;

  const VerifyCacheModel({
    required this.live,
    this.cached,
  });

  factory VerifyCacheModel.fromJson(Map<String, dynamic> json) {
    return VerifyCacheModel(
      live: UnitStatsModel.fromJson(json['live'] as Map<String, dynamic>),
      cached: json['cached'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (live != null) map['live'] = live!.toJson();
    if (cached != null) map['cached'] = cached;
    return map;
  }

  VerifyCacheModel copyWith({
    UnitStatsModel? live,
    Map<String, dynamic>? cached,
  }) {
    return VerifyCacheModel(
      live: live ?? this.live,
      cached: cached ?? this.cached,
    );
  }

  static List<VerifyCacheModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => VerifyCacheModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `VerifyOtpDto` from the OpenAPI schema.
class VerifyOtpDto {
  final String phone;
  final String code;

  const VerifyOtpDto({
    required this.phone,
    required this.code,
  });

  factory VerifyOtpDto.fromJson(Map<String, dynamic> json) {
    return VerifyOtpDto(
      phone: json['phone'] as String,
      code: json['code'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (phone != null) map['phone'] = phone;
    if (code != null) map['code'] = code;
    return map;
  }

  VerifyOtpDto copyWith({
    String? phone,
    String? code,
  }) {
    return VerifyOtpDto(
      phone: phone ?? this.phone,
      code: code ?? this.code,
    );
  }

  static List<VerifyOtpDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => VerifyOtpDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

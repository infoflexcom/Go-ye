// GENERATED FILE — do not edit by hand.
// Source: apps/api/openapi.json, which the NestJS app emits about itself.
// Regenerate: python3 tools/gen_dart_client.py
// ignore_for_file: type=lint, unused_field, unnecessary_cast

/// `AssignFollowupDto` from the OpenAPI schema.
class AssignFollowupDto {
  final String userId;

  const AssignFollowupDto({
    required this.userId,
  });

  factory AssignFollowupDto.fromJson(Map<String, dynamic> json) {
    return AssignFollowupDto(
      userId: (json['userId'] ?? json['user_id']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['userId'] = userId;
    return map;
  }

  AssignFollowupDto copyWith({
    String? userId,
  }) {
    return AssignFollowupDto(
      userId: userId ?? this.userId,
    );
  }

  static List<AssignFollowupDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => AssignFollowupDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `AuthResultModel` from the OpenAPI schema.
class AuthResultModel {
  final String accessToken;
  final String refreshToken;
  final int expiresIn;
  final SessionUserModel user;
  final bool mustChangePassword;

  const AuthResultModel({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresIn,
    required this.user,
    required this.mustChangePassword,
  });

  factory AuthResultModel.fromJson(Map<String, dynamic> json) {
    return AuthResultModel(
      accessToken: (json['accessToken'] ?? json['access_token']) as String,
      refreshToken: (json['refreshToken'] ?? json['refresh_token']) as String,
      expiresIn: ((json['expiresIn'] ?? json['expires_in']) as num).toInt(),
      user: SessionUserModel.fromJson(json['user'] as Map<String, dynamic>),
      mustChangePassword: (json['mustChangePassword'] ?? json['must_change_password']) as bool,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['accessToken'] = accessToken;
    map['refreshToken'] = refreshToken;
    map['expiresIn'] = expiresIn;
    map['user'] = user.toJson();
    map['mustChangePassword'] = mustChangePassword;
    return map;
  }

  AuthResultModel copyWith({
    String? accessToken,
    String? refreshToken,
    int? expiresIn,
    SessionUserModel? user,
    bool? mustChangePassword,
  }) {
    return AuthResultModel(
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
      expiresIn: expiresIn ?? this.expiresIn,
      user: user ?? this.user,
      mustChangePassword: mustChangePassword ?? this.mustChangePassword,
    );
  }

  static List<AuthResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => AuthResultModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `BatchConvertsDto` from the OpenAPI schema.
class BatchConvertsDto {
  final List<Map<String, dynamic>> records;

  const BatchConvertsDto({
    required this.records,
  });

  factory BatchConvertsDto.fromJson(Map<String, dynamic> json) {
    return BatchConvertsDto(
      records: (json['records'] as List<dynamic>).map((e) => (e as Map).cast<String, dynamic>()).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['records'] = records;
    return map;
  }

  BatchConvertsDto copyWith({
    List<Map<String, dynamic>>? records,
  }) {
    return BatchConvertsDto(
      records: records ?? this.records,
    );
  }

  static List<BatchConvertsDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => BatchConvertsDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `BatchItemResultModel` from the OpenAPI schema.
class BatchItemResultModel {
  final int index;
  final String? clientUuid;
  final bool ok;
  final String? id;
  final String? ownerOrgUnitId;
  final String? error;

  const BatchItemResultModel({
    required this.index,
    required this.clientUuid,
    required this.ok,
    this.id,
    this.ownerOrgUnitId,
    this.error,
  });

  factory BatchItemResultModel.fromJson(Map<String, dynamic> json) {
    return BatchItemResultModel(
      index: (json['index'] as num).toInt(),
      clientUuid: (json['clientUuid'] ?? json['client_uuid']) as String?,
      ok: json['ok'] as bool,
      id: json['id'] as String?,
      ownerOrgUnitId: (json['ownerOrgUnitId'] ?? json['owner_org_unit_id']) as String?,
      error: json['error'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['index'] = index;
    map['clientUuid'] = clientUuid;
    map['ok'] = ok;
    if (id != null) map['id'] = id;
    if (ownerOrgUnitId != null) map['ownerOrgUnitId'] = ownerOrgUnitId;
    if (error != null) map['error'] = error;
    return map;
  }

  BatchItemResultModel copyWith({
    int? index,
    String? clientUuid,
    bool? ok,
    String? id,
    String? ownerOrgUnitId,
    String? error,
  }) {
    return BatchItemResultModel(
      index: index ?? this.index,
      clientUuid: clientUuid ?? this.clientUuid,
      ok: ok ?? this.ok,
      id: id ?? this.id,
      ownerOrgUnitId: ownerOrgUnitId ?? this.ownerOrgUnitId,
      error: error ?? this.error,
    );
  }

  static List<BatchItemResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => BatchItemResultModel.fromJson(e as Map<String, dynamic>))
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
      orgUnitId: (json['org_unit_id'] ?? json['orgUnitId']) as String?,
      orgUnitPath: (json['org_unit_path'] ?? json['orgUnitPath']) as String?,
      language: json['language'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['role'] = role;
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

/// `ChangePasswordDto` from the OpenAPI schema.
class ChangePasswordDto {
  final String currentPassword;
  final String newPassword;

  const ChangePasswordDto({
    required this.currentPassword,
    required this.newPassword,
  });

  factory ChangePasswordDto.fromJson(Map<String, dynamic> json) {
    return ChangePasswordDto(
      currentPassword: (json['currentPassword'] ?? json['current_password']) as String,
      newPassword: (json['newPassword'] ?? json['new_password']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['currentPassword'] = currentPassword;
    map['newPassword'] = newPassword;
    return map;
  }

  ChangePasswordDto copyWith({
    String? currentPassword,
    String? newPassword,
  }) {
    return ChangePasswordDto(
      currentPassword: currentPassword ?? this.currentPassword,
      newPassword: newPassword ?? this.newPassword,
    );
  }

  static List<ChangePasswordDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ChangePasswordDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ChannelSpendModel` from the OpenAPI schema.
class ChannelSpendModel {
  final String channel;
  final double used;
  final double cap;
  final double usedPct;
  final double rejected;
  final double? projectedExhaustionDay;
  final String status;

  const ChannelSpendModel({
    required this.channel,
    required this.used,
    required this.cap,
    required this.usedPct,
    required this.rejected,
    required this.projectedExhaustionDay,
    required this.status,
  });

  factory ChannelSpendModel.fromJson(Map<String, dynamic> json) {
    return ChannelSpendModel(
      channel: json['channel'] as String,
      used: (json['used'] as num).toDouble(),
      cap: (json['cap'] as num).toDouble(),
      usedPct: ((json['usedPct'] ?? json['used_pct']) as num).toDouble(),
      rejected: (json['rejected'] as num).toDouble(),
      projectedExhaustionDay: ((json['projectedExhaustionDay'] ?? json['projected_exhaustion_day']) as num?)?.toDouble(),
      status: json['status'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['channel'] = channel;
    map['used'] = used;
    map['cap'] = cap;
    map['usedPct'] = usedPct;
    map['rejected'] = rejected;
    map['projectedExhaustionDay'] = projectedExhaustionDay;
    map['status'] = status;
    return map;
  }

  ChannelSpendModel copyWith({
    String? channel,
    double? used,
    double? cap,
    double? usedPct,
    double? rejected,
    double? projectedExhaustionDay,
    String? status,
  }) {
    return ChannelSpendModel(
      channel: channel ?? this.channel,
      used: used ?? this.used,
      cap: cap ?? this.cap,
      usedPct: usedPct ?? this.usedPct,
      rejected: rejected ?? this.rejected,
      projectedExhaustionDay: projectedExhaustionDay ?? this.projectedExhaustionDay,
      status: status ?? this.status,
    );
  }

  static List<ChannelSpendModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ChannelSpendModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ChannelStatusModel` from the OpenAPI schema.
class ChannelStatusModel {
  final String kind;
  final String provider;
  final bool configured;
  final double monthlyCap;
  final double sentThisMonth;
  final double? remaining;
  final bool allowsMessages;

  const ChannelStatusModel({
    required this.kind,
    required this.provider,
    required this.configured,
    required this.monthlyCap,
    required this.sentThisMonth,
    required this.remaining,
    required this.allowsMessages,
  });

  factory ChannelStatusModel.fromJson(Map<String, dynamic> json) {
    return ChannelStatusModel(
      kind: json['kind'] as String,
      provider: json['provider'] as String,
      configured: json['configured'] as bool,
      monthlyCap: ((json['monthlyCap'] ?? json['monthly_cap']) as num).toDouble(),
      sentThisMonth: ((json['sentThisMonth'] ?? json['sent_this_month']) as num).toDouble(),
      remaining: (json['remaining'] as num?)?.toDouble(),
      allowsMessages: (json['allowsMessages'] ?? json['allows_messages']) as bool,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['kind'] = kind;
    map['provider'] = provider;
    map['configured'] = configured;
    map['monthlyCap'] = monthlyCap;
    map['sentThisMonth'] = sentThisMonth;
    map['remaining'] = remaining;
    map['allowsMessages'] = allowsMessages;
    return map;
  }

  ChannelStatusModel copyWith({
    String? kind,
    String? provider,
    bool? configured,
    double? monthlyCap,
    double? sentThisMonth,
    double? remaining,
    bool? allowsMessages,
  }) {
    return ChannelStatusModel(
      kind: kind ?? this.kind,
      provider: provider ?? this.provider,
      configured: configured ?? this.configured,
      monthlyCap: monthlyCap ?? this.monthlyCap,
      sentThisMonth: sentThisMonth ?? this.sentThisMonth,
      remaining: remaining ?? this.remaining,
      allowsMessages: allowsMessages ?? this.allowsMessages,
    );
  }

  static List<ChannelStatusModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ChannelStatusModel.fromJson(e as Map<String, dynamic>))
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
      byStage: ((json['byStage'] ?? json['by_stage']) as List<dynamic>).map((e) => StageTotal.fromJson(e as Map<String, dynamic>)).toList(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toInt(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toInt(),
      totalUnits: ((json['totalUnits'] ?? json['total_units']) as num).toInt(),
      totalUsers: ((json['totalUsers'] ?? json['total_users']) as num).toInt(),
      convertsThisWeek: ((json['convertsThisWeek'] ?? json['converts_this_week']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['countries'] = countries.map((e) => e.toJson()).toList();
    map['regions'] = regions.map((e) => e.toJson()).toList();
    map['byStage'] = byStage.map((e) => e.toJson()).toList();
    map['totalConverts'] = totalConverts;
    map['totalMembers'] = totalMembers;
    map['totalUnits'] = totalUnits;
    map['totalUsers'] = totalUsers;
    map['convertsThisWeek'] = convertsThisWeek;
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

/// `CompleteTaskDto` from the OpenAPI schema.
class CompleteTaskDto {
  final String outcome;

  const CompleteTaskDto({
    required this.outcome,
  });

  factory CompleteTaskDto.fromJson(Map<String, dynamic> json) {
    return CompleteTaskDto(
      outcome: json['outcome'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['outcome'] = outcome;
    return map;
  }

  CompleteTaskDto copyWith({
    String? outcome,
  }) {
    return CompleteTaskDto(
      outcome: outcome ?? this.outcome,
    );
  }

  static List<CompleteTaskDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CompleteTaskDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ConsentEventModel` from the OpenAPI schema.
class ConsentEventModel {
  final String id;
  final String action;
  final String textVersion;
  final String? actorUserId;
  final String createdAt;
  final String? note;

  const ConsentEventModel({
    required this.id,
    required this.action,
    required this.textVersion,
    required this.actorUserId,
    required this.createdAt,
    this.note,
  });

  factory ConsentEventModel.fromJson(Map<String, dynamic> json) {
    return ConsentEventModel(
      id: json['id'] as String,
      action: json['action'] as String,
      textVersion: (json['text_version'] ?? json['textVersion']) as String,
      actorUserId: (json['actor_user_id'] ?? json['actorUserId']) as String?,
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
      note: json['note'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['action'] = action;
    map['text_version'] = textVersion;
    map['actor_user_id'] = actorUserId;
    map['created_at'] = createdAt;
    if (note != null) map['note'] = note;
    return map;
  }

  ConsentEventModel copyWith({
    String? id,
    String? action,
    String? textVersion,
    String? actorUserId,
    String? createdAt,
    String? note,
  }) {
    return ConsentEventModel(
      id: id ?? this.id,
      action: action ?? this.action,
      textVersion: textVersion ?? this.textVersion,
      actorUserId: actorUserId ?? this.actorUserId,
      createdAt: createdAt ?? this.createdAt,
      note: note ?? this.note,
    );
  }

  static List<ConsentEventModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ConsentEventModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ConsentModel` from the OpenAPI schema.
class ConsentModel {
  final String entity;
  final String entityId;
  final bool granted;
  final String? timestamp;
  final String textVersion;
  final String text;
  final List<ConsentEventModel> history;

  const ConsentModel({
    required this.entity,
    required this.entityId,
    required this.granted,
    required this.timestamp,
    required this.textVersion,
    required this.text,
    required this.history,
  });

  factory ConsentModel.fromJson(Map<String, dynamic> json) {
    return ConsentModel(
      entity: json['entity'] as String,
      entityId: (json['entityId'] ?? json['entity_id']) as String,
      granted: json['granted'] as bool,
      timestamp: json['timestamp'] as String?,
      textVersion: (json['textVersion'] ?? json['text_version']) as String,
      text: json['text'] as String,
      history: (json['history'] as List<dynamic>).map((e) => ConsentEventModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['entity'] = entity;
    map['entityId'] = entityId;
    map['granted'] = granted;
    map['timestamp'] = timestamp;
    map['textVersion'] = textVersion;
    map['text'] = text;
    map['history'] = history.map((e) => e.toJson()).toList();
    return map;
  }

  ConsentModel copyWith({
    String? entity,
    String? entityId,
    bool? granted,
    String? timestamp,
    String? textVersion,
    String? text,
    List<ConsentEventModel>? history,
  }) {
    return ConsentModel(
      entity: entity ?? this.entity,
      entityId: entityId ?? this.entityId,
      granted: granted ?? this.granted,
      timestamp: timestamp ?? this.timestamp,
      textVersion: textVersion ?? this.textVersion,
      text: text ?? this.text,
      history: history ?? this.history,
    );
  }

  static List<ConsentModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ConsentModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ConsentRecordDto` from the OpenAPI schema.
class ConsentRecordDto {
  final String action;
  final String? note;

  const ConsentRecordDto({
    required this.action,
    this.note,
  });

  factory ConsentRecordDto.fromJson(Map<String, dynamic> json) {
    return ConsentRecordDto(
      action: json['action'] as String,
      note: json['note'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['action'] = action;
    if (note != null) map['note'] = note;
    return map;
  }

  ConsentRecordDto copyWith({
    String? action,
    String? note,
  }) {
    return ConsentRecordDto(
      action: action ?? this.action,
      note: note ?? this.note,
    );
  }

  static List<ConsentRecordDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ConsentRecordDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ConsentResultModel` from the OpenAPI schema.
class ConsentResultModel {
  final bool ok;
  final String action;
  final String textVersion;

  const ConsentResultModel({
    required this.ok,
    required this.action,
    required this.textVersion,
  });

  factory ConsentResultModel.fromJson(Map<String, dynamic> json) {
    return ConsentResultModel(
      ok: json['ok'] as bool,
      action: json['action'] as String,
      textVersion: (json['textVersion'] ?? json['text_version']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['ok'] = ok;
    map['action'] = action;
    map['textVersion'] = textVersion;
    return map;
  }

  ConsentResultModel copyWith({
    bool? ok,
    String? action,
    String? textVersion,
  }) {
    return ConsentResultModel(
      ok: ok ?? this.ok,
      action: action ?? this.action,
      textVersion: textVersion ?? this.textVersion,
    );
  }

  static List<ConsentResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ConsentResultModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ConsentTextModel` from the OpenAPI schema.
class ConsentTextModel {
  final String version;
  final String text;

  const ConsentTextModel({
    required this.version,
    required this.text,
  });

  factory ConsentTextModel.fromJson(Map<String, dynamic> json) {
    return ConsentTextModel(
      version: json['version'] as String,
      text: json['text'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['version'] = version;
    map['text'] = text;
    return map;
  }

  ConsentTextModel copyWith({
    String? version,
    String? text,
  }) {
    return ConsentTextModel(
      version: version ?? this.version,
      text: text ?? this.text,
    );
  }

  static List<ConsentTextModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ConsentTextModel.fromJson(e as Map<String, dynamic>))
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
  final int version;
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
  final String? registeredByUserId;
  final String? registeredByName;
  final String? assignedFollowupUserName;

  const ConvertModel({
    required this.id,
    required this.fullName,
    this.phone,
    this.gender,
    this.ageRange,
    this.address,
    required this.stage,
    required this.status,
    required this.version,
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
    this.registeredByUserId,
    this.registeredByName,
    this.assignedFollowupUserName,
  });

  factory ConvertModel.fromJson(Map<String, dynamic> json) {
    return ConvertModel(
      id: json['id'] as String,
      fullName: (json['full_name'] ?? json['fullName']) as String,
      phone: json['phone'] as String?,
      gender: json['gender'] as String?,
      ageRange: (json['age_range'] ?? json['ageRange']) as String?,
      address: json['address'] as String?,
      stage: json['stage'] as String,
      status: json['status'] as String,
      version: (json['version'] as num).toInt(),
      ownerOrgUnitId: (json['owner_org_unit_id'] ?? json['ownerOrgUnitId']) as String,
      assignedParishId: (json['assigned_parish_id'] ?? json['assignedParishId']) as String?,
      assignedFollowupUserId: (json['assigned_followup_user_id'] ?? json['assignedFollowupUserId']) as String?,
      decisionDate: (json['decision_date'] ?? json['decisionDate']) as String,
      language: json['language'] as String?,
      notes: json['notes'] as String?,
      consentGiven: (json['consent_given'] ?? json['consentGiven']) as bool,
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
      updatedAt: (json['updated_at'] ?? json['updatedAt']) as String,
      ownerUnitName: (json['owner_unit_name'] ?? json['ownerUnitName']) as String?,
      registeredByUserId: (json['registered_by_user_id'] ?? json['registeredByUserId']) as String?,
      registeredByName: (json['registered_by_name'] ?? json['registeredByName']) as String?,
      assignedFollowupUserName: (json['assigned_followup_user_name'] ?? json['assignedFollowupUserName']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['full_name'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (gender != null) map['gender'] = gender;
    if (ageRange != null) map['age_range'] = ageRange;
    if (address != null) map['address'] = address;
    map['stage'] = stage;
    map['status'] = status;
    map['version'] = version;
    map['owner_org_unit_id'] = ownerOrgUnitId;
    if (assignedParishId != null) map['assigned_parish_id'] = assignedParishId;
    if (assignedFollowupUserId != null) map['assigned_followup_user_id'] = assignedFollowupUserId;
    map['decision_date'] = decisionDate;
    if (language != null) map['language'] = language;
    if (notes != null) map['notes'] = notes;
    map['consent_given'] = consentGiven;
    map['created_at'] = createdAt;
    map['updated_at'] = updatedAt;
    if (ownerUnitName != null) map['owner_unit_name'] = ownerUnitName;
    if (registeredByUserId != null) map['registered_by_user_id'] = registeredByUserId;
    if (registeredByName != null) map['registered_by_name'] = registeredByName;
    if (assignedFollowupUserName != null) map['assigned_followup_user_name'] = assignedFollowupUserName;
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
    int? version,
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
    String? registeredByUserId,
    String? registeredByName,
    String? assignedFollowupUserName,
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
      version: version ?? this.version,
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
      registeredByUserId: registeredByUserId ?? this.registeredByUserId,
      registeredByName: registeredByName ?? this.registeredByName,
      assignedFollowupUserName: assignedFollowupUserName ?? this.assignedFollowupUserName,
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
  final int total;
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
      pageSize: ((json['pageSize'] ?? json['page_size']) as num).toInt(),
      total: (json['total'] as num).toInt(),
      data: (json['data'] as List<dynamic>).map((e) => ConvertModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['page'] = page;
    map['pageSize'] = pageSize;
    map['total'] = total;
    map['data'] = data.map((e) => e.toJson()).toList();
    return map;
  }

  ConvertPageModel copyWith({
    int? page,
    int? pageSize,
    int? total,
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

/// `CostMonitorModel` from the OpenAPI schema.
class CostMonitorModel {
  final String month;
  final List<ChannelSpendModel> channels;
  final String status;

  const CostMonitorModel({
    required this.month,
    required this.channels,
    required this.status,
  });

  factory CostMonitorModel.fromJson(Map<String, dynamic> json) {
    return CostMonitorModel(
      month: json['month'] as String,
      channels: (json['channels'] as List<dynamic>).map((e) => ChannelSpendModel.fromJson(e as Map<String, dynamic>)).toList(),
      status: json['status'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['month'] = month;
    map['channels'] = channels.map((e) => e.toJson()).toList();
    map['status'] = status;
    return map;
  }

  CostMonitorModel copyWith({
    String? month,
    List<ChannelSpendModel>? channels,
    String? status,
  }) {
    return CostMonitorModel(
      month: month ?? this.month,
      channels: channels ?? this.channels,
      status: status ?? this.status,
    );
  }

  static List<CostMonitorModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CostMonitorModel.fromJson(e as Map<String, dynamic>))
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
    map['country'] = country.toJson();
    map['regions'] = regions.map((e) => e.toJson()).toList();
    map['totals'] = totals.toJson();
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

/// `CountryKpiModel` from the OpenAPI schema.
class CountryKpiModel {
  final double tractsShared;
  final double tractsOpened;
  final double decisions;
  final double contactedWithin24hPct;
  final double followupCompletionPct;
  final double baptisedWithin6MonthsPct;
  final double plantedWithin6MonthsPct;
  final double neglectedConverts;
  final double activeSoulWinners;
  final double parishesOnboarded;
  final double parishesTotal;
  final double totalConverts;
  final double totalMembers;
  final String countryId;
  final String countryName;
  final List<RegionKpiModel> regions;

  const CountryKpiModel({
    required this.tractsShared,
    required this.tractsOpened,
    required this.decisions,
    required this.contactedWithin24hPct,
    required this.followupCompletionPct,
    required this.baptisedWithin6MonthsPct,
    required this.plantedWithin6MonthsPct,
    required this.neglectedConverts,
    required this.activeSoulWinners,
    required this.parishesOnboarded,
    required this.parishesTotal,
    required this.totalConverts,
    required this.totalMembers,
    required this.countryId,
    required this.countryName,
    required this.regions,
  });

  factory CountryKpiModel.fromJson(Map<String, dynamic> json) {
    return CountryKpiModel(
      tractsShared: ((json['tractsShared'] ?? json['tracts_shared']) as num).toDouble(),
      tractsOpened: ((json['tractsOpened'] ?? json['tracts_opened']) as num).toDouble(),
      decisions: (json['decisions'] as num).toDouble(),
      contactedWithin24hPct: ((json['contactedWithin24hPct'] ?? json['contacted_within24h_pct']) as num).toDouble(),
      followupCompletionPct: ((json['followupCompletionPct'] ?? json['followup_completion_pct']) as num).toDouble(),
      baptisedWithin6MonthsPct: ((json['baptisedWithin6MonthsPct'] ?? json['baptised_within6_months_pct']) as num).toDouble(),
      plantedWithin6MonthsPct: ((json['plantedWithin6MonthsPct'] ?? json['planted_within6_months_pct']) as num).toDouble(),
      neglectedConverts: ((json['neglectedConverts'] ?? json['neglected_converts']) as num).toDouble(),
      activeSoulWinners: ((json['activeSoulWinners'] ?? json['active_soul_winners']) as num).toDouble(),
      parishesOnboarded: ((json['parishesOnboarded'] ?? json['parishes_onboarded']) as num).toDouble(),
      parishesTotal: ((json['parishesTotal'] ?? json['parishes_total']) as num).toDouble(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toDouble(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toDouble(),
      countryId: (json['countryId'] ?? json['country_id']) as String,
      countryName: (json['countryName'] ?? json['country_name']) as String,
      regions: (json['regions'] as List<dynamic>).map((e) => RegionKpiModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['tractsShared'] = tractsShared;
    map['tractsOpened'] = tractsOpened;
    map['decisions'] = decisions;
    map['contactedWithin24hPct'] = contactedWithin24hPct;
    map['followupCompletionPct'] = followupCompletionPct;
    map['baptisedWithin6MonthsPct'] = baptisedWithin6MonthsPct;
    map['plantedWithin6MonthsPct'] = plantedWithin6MonthsPct;
    map['neglectedConverts'] = neglectedConverts;
    map['activeSoulWinners'] = activeSoulWinners;
    map['parishesOnboarded'] = parishesOnboarded;
    map['parishesTotal'] = parishesTotal;
    map['totalConverts'] = totalConverts;
    map['totalMembers'] = totalMembers;
    map['countryId'] = countryId;
    map['countryName'] = countryName;
    map['regions'] = regions.map((e) => e.toJson()).toList();
    return map;
  }

  CountryKpiModel copyWith({
    double? tractsShared,
    double? tractsOpened,
    double? decisions,
    double? contactedWithin24hPct,
    double? followupCompletionPct,
    double? baptisedWithin6MonthsPct,
    double? plantedWithin6MonthsPct,
    double? neglectedConverts,
    double? activeSoulWinners,
    double? parishesOnboarded,
    double? parishesTotal,
    double? totalConverts,
    double? totalMembers,
    String? countryId,
    String? countryName,
    List<RegionKpiModel>? regions,
  }) {
    return CountryKpiModel(
      tractsShared: tractsShared ?? this.tractsShared,
      tractsOpened: tractsOpened ?? this.tractsOpened,
      decisions: decisions ?? this.decisions,
      contactedWithin24hPct: contactedWithin24hPct ?? this.contactedWithin24hPct,
      followupCompletionPct: followupCompletionPct ?? this.followupCompletionPct,
      baptisedWithin6MonthsPct: baptisedWithin6MonthsPct ?? this.baptisedWithin6MonthsPct,
      plantedWithin6MonthsPct: plantedWithin6MonthsPct ?? this.plantedWithin6MonthsPct,
      neglectedConverts: neglectedConverts ?? this.neglectedConverts,
      activeSoulWinners: activeSoulWinners ?? this.activeSoulWinners,
      parishesOnboarded: parishesOnboarded ?? this.parishesOnboarded,
      parishesTotal: parishesTotal ?? this.parishesTotal,
      totalConverts: totalConverts ?? this.totalConverts,
      totalMembers: totalMembers ?? this.totalMembers,
      countryId: countryId ?? this.countryId,
      countryName: countryName ?? this.countryName,
      regions: regions ?? this.regions,
    );
  }

  static List<CountryKpiModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CountryKpiModel.fromJson(e as Map<String, dynamic>))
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
      countryId: (json['countryId'] ?? json['country_id']) as String,
      name: json['name'] as String,
      regionCount: ((json['regionCount'] ?? json['region_count']) as num).toInt(),
      directConverts: ((json['directConverts'] ?? json['direct_converts']) as num).toInt(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toInt(),
      directMembers: ((json['directMembers'] ?? json['direct_members']) as num).toInt(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['countryId'] = countryId;
    map['name'] = name;
    map['regionCount'] = regionCount;
    map['directConverts'] = directConverts;
    map['totalConverts'] = totalConverts;
    map['directMembers'] = directMembers;
    map['totalMembers'] = totalMembers;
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
      directConverts: ((json['directConverts'] ?? json['direct_converts']) as num).toInt(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toInt(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['name'] = name;
    map['directConverts'] = directConverts;
    map['totalConverts'] = totalConverts;
    map['totalMembers'] = totalMembers;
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
    map['fullName'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (gender != null) map['gender'] = gender;
    if (ageRange != null) map['ageRange'] = ageRange;
    if (address != null) map['address'] = address;
    if (decisionDate != null) map['decisionDate'] = decisionDate;
    if (language != null) map['language'] = language;
    if (notes != null) map['notes'] = notes;
    map['consentGiven'] = consentGiven;
    map['ownerOrgUnitId'] = ownerOrgUnitId;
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

/// `CreateFeatureDto` from the OpenAPI schema.
class CreateFeatureDto {
  final String title;
  final String? detail;

  const CreateFeatureDto({
    required this.title,
    this.detail,
  });

  factory CreateFeatureDto.fromJson(Map<String, dynamic> json) {
    return CreateFeatureDto(
      title: json['title'] as String,
      detail: json['detail'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['title'] = title;
    if (detail != null) map['detail'] = detail;
    return map;
  }

  CreateFeatureDto copyWith({
    String? title,
    String? detail,
  }) {
    return CreateFeatureDto(
      title: title ?? this.title,
      detail: detail ?? this.detail,
    );
  }

  static List<CreateFeatureDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CreateFeatureDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CreateFeedbackDto` from the OpenAPI schema.
class CreateFeedbackDto {
  final String category;
  final String body;
  final String? screen;
  final String? appVersion;

  const CreateFeedbackDto({
    required this.category,
    required this.body,
    this.screen,
    this.appVersion,
  });

  factory CreateFeedbackDto.fromJson(Map<String, dynamic> json) {
    return CreateFeedbackDto(
      category: json['category'] as String,
      body: json['body'] as String,
      screen: json['screen'] as String?,
      appVersion: (json['appVersion'] ?? json['app_version']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['category'] = category;
    map['body'] = body;
    if (screen != null) map['screen'] = screen;
    if (appVersion != null) map['appVersion'] = appVersion;
    return map;
  }

  CreateFeedbackDto copyWith({
    String? category,
    String? body,
    String? screen,
    String? appVersion,
  }) {
    return CreateFeedbackDto(
      category: category ?? this.category,
      body: body ?? this.body,
      screen: screen ?? this.screen,
      appVersion: appVersion ?? this.appVersion,
    );
  }

  static List<CreateFeedbackDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CreateFeedbackDto.fromJson(e as Map<String, dynamic>))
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
    map['fullName'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (gender != null) map['gender'] = gender;
    if (dateOfBirth != null) map['dateOfBirth'] = dateOfBirth;
    if (address != null) map['address'] = address;
    if (maritalStatus != null) map['maritalStatus'] = maritalStatus;
    if (department != null) map['department'] = department;
    if (dateJoined != null) map['dateJoined'] = dateJoined;
    map['orgUnitId'] = orgUnitId;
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
  final String? leaderUserId;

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
    this.leaderUserId,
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
      leaderUserId: (json['leaderUserId'] ?? json['leader_user_id']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['level'] = level;
    map['name'] = name;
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
    String? leaderUserId,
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
      leaderUserId: leaderUserId ?? this.leaderUserId,
    );
  }

  static List<CreateOrgUnitDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CreateOrgUnitDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `CreateTractDto` from the OpenAPI schema.
class CreateTractDto {
  final String title;
  final String language;
  final String kind;
  final String? body;
  final String? mediaUrl;
  final String? thumbnailUrl;
  final bool? isPublished;

  const CreateTractDto({
    required this.title,
    required this.language,
    required this.kind,
    this.body,
    this.mediaUrl,
    this.thumbnailUrl,
    this.isPublished,
  });

  factory CreateTractDto.fromJson(Map<String, dynamic> json) {
    return CreateTractDto(
      title: json['title'] as String,
      language: json['language'] as String,
      kind: json['kind'] as String,
      body: json['body'] as String?,
      mediaUrl: (json['mediaUrl'] ?? json['media_url']) as String?,
      thumbnailUrl: (json['thumbnailUrl'] ?? json['thumbnail_url']) as String?,
      isPublished: (json['isPublished'] ?? json['is_published']) as bool?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['title'] = title;
    map['language'] = language;
    map['kind'] = kind;
    if (body != null) map['body'] = body;
    if (mediaUrl != null) map['mediaUrl'] = mediaUrl;
    if (thumbnailUrl != null) map['thumbnailUrl'] = thumbnailUrl;
    if (isPublished != null) map['isPublished'] = isPublished;
    return map;
  }

  CreateTractDto copyWith({
    String? title,
    String? language,
    String? kind,
    String? body,
    String? mediaUrl,
    String? thumbnailUrl,
    bool? isPublished,
  }) {
    return CreateTractDto(
      title: title ?? this.title,
      language: language ?? this.language,
      kind: kind ?? this.kind,
      body: body ?? this.body,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      isPublished: isPublished ?? this.isPublished,
    );
  }

  static List<CreateTractDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => CreateTractDto.fromJson(e as Map<String, dynamic>))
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
    map['name'] = name;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    map['role'] = role;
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

/// `DashboardModel` from the OpenAPI schema.
class DashboardModel {
  final String unitId;
  final String level;
  final String name;
  final String path;
  final int directConverts;
  final int totalConverts;
  final int directMembers;
  final int totalMembers;
  final List<StageCountModel> byStage;
  final int contactedWithin24h;
  final int followupCompletionRate;
  final int neglectedConverts;
  final int baptisedPct;
  final int plantedPct;
  final int newThisWeek;
  final int newThisMonth;
  final int tractsShared;

  const DashboardModel({
    required this.unitId,
    required this.level,
    required this.name,
    required this.path,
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

  factory DashboardModel.fromJson(Map<String, dynamic> json) {
    return DashboardModel(
      unitId: (json['unitId'] ?? json['unit_id']) as String,
      level: json['level'] as String,
      name: json['name'] as String,
      path: json['path'] as String,
      directConverts: ((json['directConverts'] ?? json['direct_converts']) as num).toInt(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toInt(),
      directMembers: ((json['directMembers'] ?? json['direct_members']) as num).toInt(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toInt(),
      byStage: ((json['byStage'] ?? json['by_stage']) as List<dynamic>).map((e) => StageCountModel.fromJson(e as Map<String, dynamic>)).toList(),
      contactedWithin24h: ((json['contactedWithin24h'] ?? json['contacted_within24h']) as num).toInt(),
      followupCompletionRate: ((json['followupCompletionRate'] ?? json['followup_completion_rate']) as num).toInt(),
      neglectedConverts: ((json['neglectedConverts'] ?? json['neglected_converts']) as num).toInt(),
      baptisedPct: ((json['baptisedPct'] ?? json['baptised_pct']) as num).toInt(),
      plantedPct: ((json['plantedPct'] ?? json['planted_pct']) as num).toInt(),
      newThisWeek: ((json['newThisWeek'] ?? json['new_this_week']) as num).toInt(),
      newThisMonth: ((json['newThisMonth'] ?? json['new_this_month']) as num).toInt(),
      tractsShared: ((json['tractsShared'] ?? json['tracts_shared']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['unitId'] = unitId;
    map['level'] = level;
    map['name'] = name;
    map['path'] = path;
    map['directConverts'] = directConverts;
    map['totalConverts'] = totalConverts;
    map['directMembers'] = directMembers;
    map['totalMembers'] = totalMembers;
    map['byStage'] = byStage.map((e) => e.toJson()).toList();
    map['contactedWithin24h'] = contactedWithin24h;
    map['followupCompletionRate'] = followupCompletionRate;
    map['neglectedConverts'] = neglectedConverts;
    map['baptisedPct'] = baptisedPct;
    map['plantedPct'] = plantedPct;
    map['newThisWeek'] = newThisWeek;
    map['newThisMonth'] = newThisMonth;
    map['tractsShared'] = tractsShared;
    return map;
  }

  DashboardModel copyWith({
    String? unitId,
    String? level,
    String? name,
    String? path,
    int? directConverts,
    int? totalConverts,
    int? directMembers,
    int? totalMembers,
    List<StageCountModel>? byStage,
    int? contactedWithin24h,
    int? followupCompletionRate,
    int? neglectedConverts,
    int? baptisedPct,
    int? plantedPct,
    int? newThisWeek,
    int? newThisMonth,
    int? tractsShared,
  }) {
    return DashboardModel(
      unitId: unitId ?? this.unitId,
      level: level ?? this.level,
      name: name ?? this.name,
      path: path ?? this.path,
      directConverts: directConverts ?? this.directConverts,
      totalConverts: totalConverts ?? this.totalConverts,
      directMembers: directMembers ?? this.directMembers,
      totalMembers: totalMembers ?? this.totalMembers,
      byStage: byStage ?? this.byStage,
      contactedWithin24h: contactedWithin24h ?? this.contactedWithin24h,
      followupCompletionRate: followupCompletionRate ?? this.followupCompletionRate,
      neglectedConverts: neglectedConverts ?? this.neglectedConverts,
      baptisedPct: baptisedPct ?? this.baptisedPct,
      plantedPct: plantedPct ?? this.plantedPct,
      newThisWeek: newThisWeek ?? this.newThisWeek,
      newThisMonth: newThisMonth ?? this.newThisMonth,
      tractsShared: tractsShared ?? this.tractsShared,
    );
  }

  static List<DashboardModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => DashboardModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `DatabaseHealthModel` from the OpenAPI schema.
class DatabaseHealthModel {
  final bool reachable;
  final double? latencyMs;
  final bool schemaReady;
  final Map<String, dynamic>? largest;
  final double? oldestTransactionAgeSeconds;
  final String status;

  const DatabaseHealthModel({
    required this.reachable,
    required this.latencyMs,
    required this.schemaReady,
    required this.largest,
    required this.oldestTransactionAgeSeconds,
    required this.status,
  });

  factory DatabaseHealthModel.fromJson(Map<String, dynamic> json) {
    return DatabaseHealthModel(
      reachable: json['reachable'] as bool,
      latencyMs: ((json['latencyMs'] ?? json['latency_ms']) as num?)?.toDouble(),
      schemaReady: (json['schemaReady'] ?? json['schema_ready']) as bool,
      largest: json['largest'] as Map<String, dynamic>?,
      oldestTransactionAgeSeconds: ((json['oldestTransactionAgeSeconds'] ?? json['oldest_transaction_age_seconds']) as num?)?.toDouble(),
      status: json['status'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['reachable'] = reachable;
    map['latencyMs'] = latencyMs;
    map['schemaReady'] = schemaReady;
    map['largest'] = largest;
    map['oldestTransactionAgeSeconds'] = oldestTransactionAgeSeconds;
    map['status'] = status;
    return map;
  }

  DatabaseHealthModel copyWith({
    bool? reachable,
    double? latencyMs,
    bool? schemaReady,
    Map<String, dynamic>? largest,
    double? oldestTransactionAgeSeconds,
    String? status,
  }) {
    return DatabaseHealthModel(
      reachable: reachable ?? this.reachable,
      latencyMs: latencyMs ?? this.latencyMs,
      schemaReady: schemaReady ?? this.schemaReady,
      largest: largest ?? this.largest,
      oldestTransactionAgeSeconds: oldestTransactionAgeSeconds ?? this.oldestTransactionAgeSeconds,
      status: status ?? this.status,
    );
  }

  static List<DatabaseHealthModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => DatabaseHealthModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `EraseDto` from the OpenAPI schema.
class EraseDto {
  final String? reason;

  const EraseDto({
    this.reason,
  });

  factory EraseDto.fromJson(Map<String, dynamic> json) {
    return EraseDto(
      reason: json['reason'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (reason != null) map['reason'] = reason;
    return map;
  }

  EraseDto copyWith({
    String? reason,
  }) {
    return EraseDto(
      reason: reason ?? this.reason,
    );
  }

  static List<EraseDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => EraseDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `ErasureResultModel` from the OpenAPI schema.
class ErasureResultModel {
  final bool ok;
  final String requestId;
  final String method;
  final List<String> clearedFields;

  const ErasureResultModel({
    required this.ok,
    required this.requestId,
    required this.method,
    required this.clearedFields,
  });

  factory ErasureResultModel.fromJson(Map<String, dynamic> json) {
    return ErasureResultModel(
      ok: json['ok'] as bool,
      requestId: (json['requestId'] ?? json['request_id']) as String,
      method: json['method'] as String,
      clearedFields: ((json['clearedFields'] ?? json['cleared_fields']) as List<dynamic>).cast<String>(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['ok'] = ok;
    map['requestId'] = requestId;
    map['method'] = method;
    map['clearedFields'] = clearedFields;
    return map;
  }

  ErasureResultModel copyWith({
    bool? ok,
    String? requestId,
    String? method,
    List<String>? clearedFields,
  }) {
    return ErasureResultModel(
      ok: ok ?? this.ok,
      requestId: requestId ?? this.requestId,
      method: method ?? this.method,
      clearedFields: clearedFields ?? this.clearedFields,
    );
  }

  static List<ErasureResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ErasureResultModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `EscalateDto` from the OpenAPI schema.
class EscalateDto {
  final String? asOf;

  const EscalateDto({
    this.asOf,
  });

  factory EscalateDto.fromJson(Map<String, dynamic> json) {
    return EscalateDto(
      asOf: (json['asOf'] ?? json['as_of']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (asOf != null) map['asOf'] = asOf;
    return map;
  }

  EscalateDto copyWith({
    String? asOf,
  }) {
    return EscalateDto(
      asOf: asOf ?? this.asOf,
    );
  }

  static List<EscalateDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => EscalateDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `FeatureRequestModel` from the OpenAPI schema.
class FeatureRequestModel {
  final String id;
  final String? userId;
  final String userName;
  final String userRole;
  final String title;
  final String detail;
  final String status;
  final String? shippedIn;
  final String? adminNote;
  final double votes;
  final bool voted;
  final String createdAt;
  final String updatedAt;

  const FeatureRequestModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.title,
    required this.detail,
    required this.status,
    required this.shippedIn,
    required this.adminNote,
    required this.votes,
    required this.voted,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FeatureRequestModel.fromJson(Map<String, dynamic> json) {
    return FeatureRequestModel(
      id: json['id'] as String,
      userId: (json['user_id'] ?? json['userId']) as String?,
      userName: (json['user_name'] ?? json['userName']) as String,
      userRole: (json['user_role'] ?? json['userRole']) as String,
      title: json['title'] as String,
      detail: json['detail'] as String,
      status: json['status'] as String,
      shippedIn: (json['shipped_in'] ?? json['shippedIn']) as String?,
      adminNote: (json['admin_note'] ?? json['adminNote']) as String?,
      votes: (json['votes'] as num).toDouble(),
      voted: json['voted'] as bool,
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
      updatedAt: (json['updated_at'] ?? json['updatedAt']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['user_id'] = userId;
    map['user_name'] = userName;
    map['user_role'] = userRole;
    map['title'] = title;
    map['detail'] = detail;
    map['status'] = status;
    map['shipped_in'] = shippedIn;
    map['admin_note'] = adminNote;
    map['votes'] = votes;
    map['voted'] = voted;
    map['created_at'] = createdAt;
    map['updated_at'] = updatedAt;
    return map;
  }

  FeatureRequestModel copyWith({
    String? id,
    String? userId,
    String? userName,
    String? userRole,
    String? title,
    String? detail,
    String? status,
    String? shippedIn,
    String? adminNote,
    double? votes,
    bool? voted,
    String? createdAt,
    String? updatedAt,
  }) {
    return FeatureRequestModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userRole: userRole ?? this.userRole,
      title: title ?? this.title,
      detail: detail ?? this.detail,
      status: status ?? this.status,
      shippedIn: shippedIn ?? this.shippedIn,
      adminNote: adminNote ?? this.adminNote,
      votes: votes ?? this.votes,
      voted: voted ?? this.voted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static List<FeatureRequestModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => FeatureRequestModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `FeedbackCountsModel` from the OpenAPI schema.
class FeedbackCountsModel {
  final double newCount;
  final double inProgress;
  final double answered;
  final double closed;

  const FeedbackCountsModel({
    required this.newCount,
    required this.inProgress,
    required this.answered,
    required this.closed,
  });

  factory FeedbackCountsModel.fromJson(Map<String, dynamic> json) {
    return FeedbackCountsModel(
      newCount: ((json['newCount'] ?? json['new_count']) as num).toDouble(),
      inProgress: ((json['inProgress'] ?? json['in_progress']) as num).toDouble(),
      answered: (json['answered'] as num).toDouble(),
      closed: (json['closed'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['newCount'] = newCount;
    map['inProgress'] = inProgress;
    map['answered'] = answered;
    map['closed'] = closed;
    return map;
  }

  FeedbackCountsModel copyWith({
    double? newCount,
    double? inProgress,
    double? answered,
    double? closed,
  }) {
    return FeedbackCountsModel(
      newCount: newCount ?? this.newCount,
      inProgress: inProgress ?? this.inProgress,
      answered: answered ?? this.answered,
      closed: closed ?? this.closed,
    );
  }

  static List<FeedbackCountsModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => FeedbackCountsModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `FeedbackInboxModel` from the OpenAPI schema.
class FeedbackInboxModel {
  final List<FeedbackModel> items;
  final double total;
  final FeedbackCountsModel counts;

  const FeedbackInboxModel({
    required this.items,
    required this.total,
    required this.counts,
  });

  factory FeedbackInboxModel.fromJson(Map<String, dynamic> json) {
    return FeedbackInboxModel(
      items: (json['items'] as List<dynamic>).map((e) => FeedbackModel.fromJson(e as Map<String, dynamic>)).toList(),
      total: (json['total'] as num).toDouble(),
      counts: FeedbackCountsModel.fromJson(json['counts'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['items'] = items.map((e) => e.toJson()).toList();
    map['total'] = total;
    map['counts'] = counts.toJson();
    return map;
  }

  FeedbackInboxModel copyWith({
    List<FeedbackModel>? items,
    double? total,
    FeedbackCountsModel? counts,
  }) {
    return FeedbackInboxModel(
      items: items ?? this.items,
      total: total ?? this.total,
      counts: counts ?? this.counts,
    );
  }

  static List<FeedbackInboxModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => FeedbackInboxModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `FeedbackModel` from the OpenAPI schema.
class FeedbackModel {
  final String id;
  final String? userId;
  final String userName;
  final String userRole;
  final String? orgUnitId;
  final String category;
  final String body;
  final String? screen;
  final String? appVersion;
  final String status;
  final String? adminNote;
  final String? handledBy;
  final String? handledAt;
  final String createdAt;
  final String updatedAt;

  const FeedbackModel({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userRole,
    required this.orgUnitId,
    required this.category,
    required this.body,
    required this.screen,
    required this.appVersion,
    required this.status,
    required this.adminNote,
    required this.handledBy,
    required this.handledAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory FeedbackModel.fromJson(Map<String, dynamic> json) {
    return FeedbackModel(
      id: json['id'] as String,
      userId: (json['user_id'] ?? json['userId']) as String?,
      userName: (json['user_name'] ?? json['userName']) as String,
      userRole: (json['user_role'] ?? json['userRole']) as String,
      orgUnitId: (json['org_unit_id'] ?? json['orgUnitId']) as String?,
      category: json['category'] as String,
      body: json['body'] as String,
      screen: json['screen'] as String?,
      appVersion: (json['app_version'] ?? json['appVersion']) as String?,
      status: json['status'] as String,
      adminNote: (json['admin_note'] ?? json['adminNote']) as String?,
      handledBy: (json['handled_by'] ?? json['handledBy']) as String?,
      handledAt: (json['handled_at'] ?? json['handledAt']) as String?,
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
      updatedAt: (json['updated_at'] ?? json['updatedAt']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['user_id'] = userId;
    map['user_name'] = userName;
    map['user_role'] = userRole;
    map['org_unit_id'] = orgUnitId;
    map['category'] = category;
    map['body'] = body;
    map['screen'] = screen;
    map['app_version'] = appVersion;
    map['status'] = status;
    map['admin_note'] = adminNote;
    map['handled_by'] = handledBy;
    map['handled_at'] = handledAt;
    map['created_at'] = createdAt;
    map['updated_at'] = updatedAt;
    return map;
  }

  FeedbackModel copyWith({
    String? id,
    String? userId,
    String? userName,
    String? userRole,
    String? orgUnitId,
    String? category,
    String? body,
    String? screen,
    String? appVersion,
    String? status,
    String? adminNote,
    String? handledBy,
    String? handledAt,
    String? createdAt,
    String? updatedAt,
  }) {
    return FeedbackModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      userRole: userRole ?? this.userRole,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      category: category ?? this.category,
      body: body ?? this.body,
      screen: screen ?? this.screen,
      appVersion: appVersion ?? this.appVersion,
      status: status ?? this.status,
      adminNote: adminNote ?? this.adminNote,
      handledBy: handledBy ?? this.handledBy,
      handledAt: handledAt ?? this.handledAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static List<FeedbackModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => FeedbackModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `FollowupAssigneeModel` from the OpenAPI schema.
class FollowupAssigneeModel {
  final String id;
  final String name;
  final String role;
  final String unitName;

  const FollowupAssigneeModel({
    required this.id,
    required this.name,
    required this.role,
    required this.unitName,
  });

  factory FollowupAssigneeModel.fromJson(Map<String, dynamic> json) {
    return FollowupAssigneeModel(
      id: json['id'] as String,
      name: json['name'] as String,
      role: json['role'] as String,
      unitName: (json['unit_name'] ?? json['unitName']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['name'] = name;
    map['role'] = role;
    map['unit_name'] = unitName;
    return map;
  }

  FollowupAssigneeModel copyWith({
    String? id,
    String? name,
    String? role,
    String? unitName,
  }) {
    return FollowupAssigneeModel(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      unitName: unitName ?? this.unitName,
    );
  }

  static List<FollowupAssigneeModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => FollowupAssigneeModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `FollowupSummaryModel` from the OpenAPI schema.
class FollowupSummaryModel {
  final int dueToday;
  final int overdue;
  final int doneThisWeek;
  final int completionRate;

  const FollowupSummaryModel({
    required this.dueToday,
    required this.overdue,
    required this.doneThisWeek,
    required this.completionRate,
  });

  factory FollowupSummaryModel.fromJson(Map<String, dynamic> json) {
    return FollowupSummaryModel(
      dueToday: ((json['dueToday'] ?? json['due_today']) as num).toInt(),
      overdue: (json['overdue'] as num).toInt(),
      doneThisWeek: ((json['doneThisWeek'] ?? json['done_this_week']) as num).toInt(),
      completionRate: ((json['completionRate'] ?? json['completion_rate']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['dueToday'] = dueToday;
    map['overdue'] = overdue;
    map['doneThisWeek'] = doneThisWeek;
    map['completionRate'] = completionRate;
    return map;
  }

  FollowupSummaryModel copyWith({
    int? dueToday,
    int? overdue,
    int? doneThisWeek,
    int? completionRate,
  }) {
    return FollowupSummaryModel(
      dueToday: dueToday ?? this.dueToday,
      overdue: overdue ?? this.overdue,
      doneThisWeek: doneThisWeek ?? this.doneThisWeek,
      completionRate: completionRate ?? this.completionRate,
    );
  }

  static List<FollowupSummaryModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => FollowupSummaryModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `FollowupTaskModel` from the OpenAPI schema.
class FollowupTaskModel {
  final String id;
  final String convertId;
  final String convertName;
  final String? convertPhone;
  final String? assignedUserId;
  final String? assignedUserName;
  final String kind;
  final String dueAt;
  final String status;
  final String? outcome;
  final String? completedAt;
  final int escalationLevel;
  final String? escalatedToUserId;
  final String? orgUnitId;
  final bool overdue;

  const FollowupTaskModel({
    required this.id,
    required this.convertId,
    required this.convertName,
    this.convertPhone,
    this.assignedUserId,
    this.assignedUserName,
    required this.kind,
    required this.dueAt,
    required this.status,
    this.outcome,
    this.completedAt,
    required this.escalationLevel,
    this.escalatedToUserId,
    this.orgUnitId,
    required this.overdue,
  });

  factory FollowupTaskModel.fromJson(Map<String, dynamic> json) {
    return FollowupTaskModel(
      id: json['id'] as String,
      convertId: (json['convert_id'] ?? json['convertId']) as String,
      convertName: (json['convert_name'] ?? json['convertName']) as String,
      convertPhone: (json['convert_phone'] ?? json['convertPhone']) as String?,
      assignedUserId: (json['assigned_user_id'] ?? json['assignedUserId']) as String?,
      assignedUserName: (json['assigned_user_name'] ?? json['assignedUserName']) as String?,
      kind: json['kind'] as String,
      dueAt: (json['due_at'] ?? json['dueAt']) as String,
      status: json['status'] as String,
      outcome: json['outcome'] as String?,
      completedAt: (json['completed_at'] ?? json['completedAt']) as String?,
      escalationLevel: ((json['escalation_level'] ?? json['escalationLevel']) as num).toInt(),
      escalatedToUserId: (json['escalated_to_user_id'] ?? json['escalatedToUserId']) as String?,
      orgUnitId: (json['org_unit_id'] ?? json['orgUnitId']) as String?,
      overdue: json['overdue'] as bool,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['convert_id'] = convertId;
    map['convert_name'] = convertName;
    if (convertPhone != null) map['convert_phone'] = convertPhone;
    if (assignedUserId != null) map['assigned_user_id'] = assignedUserId;
    if (assignedUserName != null) map['assigned_user_name'] = assignedUserName;
    map['kind'] = kind;
    map['due_at'] = dueAt;
    map['status'] = status;
    if (outcome != null) map['outcome'] = outcome;
    if (completedAt != null) map['completed_at'] = completedAt;
    map['escalation_level'] = escalationLevel;
    if (escalatedToUserId != null) map['escalated_to_user_id'] = escalatedToUserId;
    if (orgUnitId != null) map['org_unit_id'] = orgUnitId;
    map['overdue'] = overdue;
    return map;
  }

  FollowupTaskModel copyWith({
    String? id,
    String? convertId,
    String? convertName,
    String? convertPhone,
    String? assignedUserId,
    String? assignedUserName,
    String? kind,
    String? dueAt,
    String? status,
    String? outcome,
    String? completedAt,
    int? escalationLevel,
    String? escalatedToUserId,
    String? orgUnitId,
    bool? overdue,
  }) {
    return FollowupTaskModel(
      id: id ?? this.id,
      convertId: convertId ?? this.convertId,
      convertName: convertName ?? this.convertName,
      convertPhone: convertPhone ?? this.convertPhone,
      assignedUserId: assignedUserId ?? this.assignedUserId,
      assignedUserName: assignedUserName ?? this.assignedUserName,
      kind: kind ?? this.kind,
      dueAt: dueAt ?? this.dueAt,
      status: status ?? this.status,
      outcome: outcome ?? this.outcome,
      completedAt: completedAt ?? this.completedAt,
      escalationLevel: escalationLevel ?? this.escalationLevel,
      escalatedToUserId: escalatedToUserId ?? this.escalatedToUserId,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      overdue: overdue ?? this.overdue,
    );
  }

  static List<FollowupTaskModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => FollowupTaskModel.fromJson(e as Map<String, dynamic>))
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
    map['status'] = status;
    map['service'] = service;
    map['version'] = version;
    map['database'] = database;
    map['schema'] = schema;
    map['timestamp'] = timestamp;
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

/// `ImportMembersResultModel` from the OpenAPI schema.
class ImportMembersResultModel {
  final int created;
  final int duplicates;
  final List<Map<String, dynamic>> rows;
  final List<Map<String, dynamic>> errors;

  const ImportMembersResultModel({
    required this.created,
    required this.duplicates,
    required this.rows,
    required this.errors,
  });

  factory ImportMembersResultModel.fromJson(Map<String, dynamic> json) {
    return ImportMembersResultModel(
      created: (json['created'] as num).toInt(),
      duplicates: (json['duplicates'] as num).toInt(),
      rows: (json['rows'] as List<dynamic>).map((e) => (e as Map).cast<String, dynamic>()).toList(),
      errors: (json['errors'] as List<dynamic>).map((e) => (e as Map).cast<String, dynamic>()).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['created'] = created;
    map['duplicates'] = duplicates;
    map['rows'] = rows;
    map['errors'] = errors;
    return map;
  }

  ImportMembersResultModel copyWith({
    int? created,
    int? duplicates,
    List<Map<String, dynamic>>? rows,
    List<Map<String, dynamic>>? errors,
  }) {
    return ImportMembersResultModel(
      created: created ?? this.created,
      duplicates: duplicates ?? this.duplicates,
      rows: rows ?? this.rows,
      errors: errors ?? this.errors,
    );
  }

  static List<ImportMembersResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ImportMembersResultModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `KpiPeriodModel` from the OpenAPI schema.
class KpiPeriodModel {
  final String from;
  final String to;
  final String label;

  const KpiPeriodModel({
    required this.from,
    required this.to,
    required this.label,
  });

  factory KpiPeriodModel.fromJson(Map<String, dynamic> json) {
    return KpiPeriodModel(
      from: json['from'] as String,
      to: json['to'] as String,
      label: json['label'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['from'] = from;
    map['to'] = to;
    map['label'] = label;
    return map;
  }

  KpiPeriodModel copyWith({
    String? from,
    String? to,
    String? label,
  }) {
    return KpiPeriodModel(
      from: from ?? this.from,
      to: to ?? this.to,
      label: label ?? this.label,
    );
  }

  static List<KpiPeriodModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => KpiPeriodModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `KpiReportModel` from the OpenAPI schema.
class KpiReportModel {
  final KpiPeriodModel period;
  final String scope;
  final String? countryId;
  final String? countryName;
  final String? unitId;
  final String? unitName;
  final String? unitLevel;
  final KpiTotalsModel totals;
  final List<CountryKpiModel> countries;
  final KpiTargetsModel targets;
  final String generatedAt;

  const KpiReportModel({
    required this.period,
    required this.scope,
    required this.countryId,
    required this.countryName,
    this.unitId,
    this.unitName,
    this.unitLevel,
    required this.totals,
    required this.countries,
    required this.targets,
    required this.generatedAt,
  });

  factory KpiReportModel.fromJson(Map<String, dynamic> json) {
    return KpiReportModel(
      period: KpiPeriodModel.fromJson(json['period'] as Map<String, dynamic>),
      scope: json['scope'] as String,
      countryId: (json['countryId'] ?? json['country_id']) as String?,
      countryName: (json['countryName'] ?? json['country_name']) as String?,
      unitId: (json['unitId'] ?? json['unit_id']) as String?,
      unitName: (json['unitName'] ?? json['unit_name']) as String?,
      unitLevel: (json['unitLevel'] ?? json['unit_level']) as String?,
      totals: KpiTotalsModel.fromJson(json['totals'] as Map<String, dynamic>),
      countries: (json['countries'] as List<dynamic>).map((e) => CountryKpiModel.fromJson(e as Map<String, dynamic>)).toList(),
      targets: KpiTargetsModel.fromJson(json['targets'] as Map<String, dynamic>),
      generatedAt: (json['generatedAt'] ?? json['generated_at']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['period'] = period.toJson();
    map['scope'] = scope;
    map['countryId'] = countryId;
    map['countryName'] = countryName;
    if (unitId != null) map['unitId'] = unitId;
    if (unitName != null) map['unitName'] = unitName;
    if (unitLevel != null) map['unitLevel'] = unitLevel;
    map['totals'] = totals.toJson();
    map['countries'] = countries.map((e) => e.toJson()).toList();
    map['targets'] = targets.toJson();
    map['generatedAt'] = generatedAt;
    return map;
  }

  KpiReportModel copyWith({
    KpiPeriodModel? period,
    String? scope,
    String? countryId,
    String? countryName,
    String? unitId,
    String? unitName,
    String? unitLevel,
    KpiTotalsModel? totals,
    List<CountryKpiModel>? countries,
    KpiTargetsModel? targets,
    String? generatedAt,
  }) {
    return KpiReportModel(
      period: period ?? this.period,
      scope: scope ?? this.scope,
      countryId: countryId ?? this.countryId,
      countryName: countryName ?? this.countryName,
      unitId: unitId ?? this.unitId,
      unitName: unitName ?? this.unitName,
      unitLevel: unitLevel ?? this.unitLevel,
      totals: totals ?? this.totals,
      countries: countries ?? this.countries,
      targets: targets ?? this.targets,
      generatedAt: generatedAt ?? this.generatedAt,
    );
  }

  static List<KpiReportModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => KpiReportModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `KpiTargetModel` from the OpenAPI schema.
class KpiTargetModel {
  final double? target;
  final bool? met;
  final String basis;

  const KpiTargetModel({
    required this.target,
    required this.met,
    required this.basis,
  });

  factory KpiTargetModel.fromJson(Map<String, dynamic> json) {
    return KpiTargetModel(
      target: (json['target'] as num?)?.toDouble(),
      met: json['met'] as bool?,
      basis: json['basis'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['target'] = target;
    map['met'] = met;
    map['basis'] = basis;
    return map;
  }

  KpiTargetModel copyWith({
    double? target,
    bool? met,
    String? basis,
  }) {
    return KpiTargetModel(
      target: target ?? this.target,
      met: met ?? this.met,
      basis: basis ?? this.basis,
    );
  }

  static List<KpiTargetModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => KpiTargetModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `KpiTargetsModel` from the OpenAPI schema.
class KpiTargetsModel {
  final KpiTargetModel followupCompletionPct;
  final KpiTargetModel contactedWithin24hPct;
  final KpiTargetModel baptisedWithin6MonthsPct;
  final KpiTargetModel plantedWithin6MonthsPct;

  const KpiTargetsModel({
    required this.followupCompletionPct,
    required this.contactedWithin24hPct,
    required this.baptisedWithin6MonthsPct,
    required this.plantedWithin6MonthsPct,
  });

  factory KpiTargetsModel.fromJson(Map<String, dynamic> json) {
    return KpiTargetsModel(
      followupCompletionPct: KpiTargetModel.fromJson((json['followupCompletionPct'] ?? json['followup_completion_pct']) as Map<String, dynamic>),
      contactedWithin24hPct: KpiTargetModel.fromJson((json['contactedWithin24hPct'] ?? json['contacted_within24h_pct']) as Map<String, dynamic>),
      baptisedWithin6MonthsPct: KpiTargetModel.fromJson((json['baptisedWithin6MonthsPct'] ?? json['baptised_within6_months_pct']) as Map<String, dynamic>),
      plantedWithin6MonthsPct: KpiTargetModel.fromJson((json['plantedWithin6MonthsPct'] ?? json['planted_within6_months_pct']) as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['followupCompletionPct'] = followupCompletionPct.toJson();
    map['contactedWithin24hPct'] = contactedWithin24hPct.toJson();
    map['baptisedWithin6MonthsPct'] = baptisedWithin6MonthsPct.toJson();
    map['plantedWithin6MonthsPct'] = plantedWithin6MonthsPct.toJson();
    return map;
  }

  KpiTargetsModel copyWith({
    KpiTargetModel? followupCompletionPct,
    KpiTargetModel? contactedWithin24hPct,
    KpiTargetModel? baptisedWithin6MonthsPct,
    KpiTargetModel? plantedWithin6MonthsPct,
  }) {
    return KpiTargetsModel(
      followupCompletionPct: followupCompletionPct ?? this.followupCompletionPct,
      contactedWithin24hPct: contactedWithin24hPct ?? this.contactedWithin24hPct,
      baptisedWithin6MonthsPct: baptisedWithin6MonthsPct ?? this.baptisedWithin6MonthsPct,
      plantedWithin6MonthsPct: plantedWithin6MonthsPct ?? this.plantedWithin6MonthsPct,
    );
  }

  static List<KpiTargetsModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => KpiTargetsModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `KpiTotalsModel` from the OpenAPI schema.
class KpiTotalsModel {
  final double tractsShared;
  final double tractsOpened;
  final double decisions;
  final double contactedWithin24hPct;
  final double followupCompletionPct;
  final double baptisedWithin6MonthsPct;
  final double plantedWithin6MonthsPct;
  final double neglectedConverts;
  final double activeSoulWinners;
  final double parishesOnboarded;
  final double parishesTotal;
  final double totalConverts;
  final double totalMembers;

  const KpiTotalsModel({
    required this.tractsShared,
    required this.tractsOpened,
    required this.decisions,
    required this.contactedWithin24hPct,
    required this.followupCompletionPct,
    required this.baptisedWithin6MonthsPct,
    required this.plantedWithin6MonthsPct,
    required this.neglectedConverts,
    required this.activeSoulWinners,
    required this.parishesOnboarded,
    required this.parishesTotal,
    required this.totalConverts,
    required this.totalMembers,
  });

  factory KpiTotalsModel.fromJson(Map<String, dynamic> json) {
    return KpiTotalsModel(
      tractsShared: ((json['tractsShared'] ?? json['tracts_shared']) as num).toDouble(),
      tractsOpened: ((json['tractsOpened'] ?? json['tracts_opened']) as num).toDouble(),
      decisions: (json['decisions'] as num).toDouble(),
      contactedWithin24hPct: ((json['contactedWithin24hPct'] ?? json['contacted_within24h_pct']) as num).toDouble(),
      followupCompletionPct: ((json['followupCompletionPct'] ?? json['followup_completion_pct']) as num).toDouble(),
      baptisedWithin6MonthsPct: ((json['baptisedWithin6MonthsPct'] ?? json['baptised_within6_months_pct']) as num).toDouble(),
      plantedWithin6MonthsPct: ((json['plantedWithin6MonthsPct'] ?? json['planted_within6_months_pct']) as num).toDouble(),
      neglectedConverts: ((json['neglectedConverts'] ?? json['neglected_converts']) as num).toDouble(),
      activeSoulWinners: ((json['activeSoulWinners'] ?? json['active_soul_winners']) as num).toDouble(),
      parishesOnboarded: ((json['parishesOnboarded'] ?? json['parishes_onboarded']) as num).toDouble(),
      parishesTotal: ((json['parishesTotal'] ?? json['parishes_total']) as num).toDouble(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toDouble(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['tractsShared'] = tractsShared;
    map['tractsOpened'] = tractsOpened;
    map['decisions'] = decisions;
    map['contactedWithin24hPct'] = contactedWithin24hPct;
    map['followupCompletionPct'] = followupCompletionPct;
    map['baptisedWithin6MonthsPct'] = baptisedWithin6MonthsPct;
    map['plantedWithin6MonthsPct'] = plantedWithin6MonthsPct;
    map['neglectedConverts'] = neglectedConverts;
    map['activeSoulWinners'] = activeSoulWinners;
    map['parishesOnboarded'] = parishesOnboarded;
    map['parishesTotal'] = parishesTotal;
    map['totalConverts'] = totalConverts;
    map['totalMembers'] = totalMembers;
    return map;
  }

  KpiTotalsModel copyWith({
    double? tractsShared,
    double? tractsOpened,
    double? decisions,
    double? contactedWithin24hPct,
    double? followupCompletionPct,
    double? baptisedWithin6MonthsPct,
    double? plantedWithin6MonthsPct,
    double? neglectedConverts,
    double? activeSoulWinners,
    double? parishesOnboarded,
    double? parishesTotal,
    double? totalConverts,
    double? totalMembers,
  }) {
    return KpiTotalsModel(
      tractsShared: tractsShared ?? this.tractsShared,
      tractsOpened: tractsOpened ?? this.tractsOpened,
      decisions: decisions ?? this.decisions,
      contactedWithin24hPct: contactedWithin24hPct ?? this.contactedWithin24hPct,
      followupCompletionPct: followupCompletionPct ?? this.followupCompletionPct,
      baptisedWithin6MonthsPct: baptisedWithin6MonthsPct ?? this.baptisedWithin6MonthsPct,
      plantedWithin6MonthsPct: plantedWithin6MonthsPct ?? this.plantedWithin6MonthsPct,
      neglectedConverts: neglectedConverts ?? this.neglectedConverts,
      activeSoulWinners: activeSoulWinners ?? this.activeSoulWinners,
      parishesOnboarded: parishesOnboarded ?? this.parishesOnboarded,
      parishesTotal: parishesTotal ?? this.parishesTotal,
      totalConverts: totalConverts ?? this.totalConverts,
      totalMembers: totalMembers ?? this.totalMembers,
    );
  }

  static List<KpiTotalsModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => KpiTotalsModel.fromJson(e as Map<String, dynamic>))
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
  final int version;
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
    required this.version,
    required this.createdAt,
  });

  factory MemberModel.fromJson(Map<String, dynamic> json) {
    return MemberModel(
      id: json['id'] as String,
      fullName: (json['full_name'] ?? json['fullName']) as String,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      gender: json['gender'] as String?,
      dateOfBirth: (json['date_of_birth'] ?? json['dateOfBirth']) as String?,
      address: json['address'] as String?,
      maritalStatus: (json['marital_status'] ?? json['maritalStatus']) as String?,
      department: json['department'] as String?,
      dateJoined: (json['date_joined'] ?? json['dateJoined']) as String?,
      orgUnitId: (json['org_unit_id'] ?? json['orgUnitId']) as String,
      ownerUnitName: (json['owner_unit_name'] ?? json['ownerUnitName']) as String?,
      isActive: (json['is_active'] ?? json['isActive']) as bool,
      version: (json['version'] as num).toInt(),
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['full_name'] = fullName;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    if (gender != null) map['gender'] = gender;
    if (dateOfBirth != null) map['date_of_birth'] = dateOfBirth;
    if (address != null) map['address'] = address;
    if (maritalStatus != null) map['marital_status'] = maritalStatus;
    if (department != null) map['department'] = department;
    if (dateJoined != null) map['date_joined'] = dateJoined;
    map['org_unit_id'] = orgUnitId;
    if (ownerUnitName != null) map['owner_unit_name'] = ownerUnitName;
    map['is_active'] = isActive;
    map['version'] = version;
    map['created_at'] = createdAt;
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
    int? version,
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
      version: version ?? this.version,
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
  final int total;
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
      pageSize: ((json['pageSize'] ?? json['page_size']) as num).toInt(),
      total: (json['total'] as num).toInt(),
      data: (json['data'] as List<dynamic>).map((e) => MemberModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['page'] = page;
    map['pageSize'] = pageSize;
    map['total'] = total;
    map['data'] = data.map((e) => e.toJson()).toList();
    return map;
  }

  MemberPageModel copyWith({
    int? page,
    int? pageSize,
    int? total,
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

/// `MessageTotalsModel` from the OpenAPI schema.
class MessageTotalsModel {
  final double used;
  final double cap;
  final double rejected;

  const MessageTotalsModel({
    required this.used,
    required this.cap,
    required this.rejected,
  });

  factory MessageTotalsModel.fromJson(Map<String, dynamic> json) {
    return MessageTotalsModel(
      used: (json['used'] as num).toDouble(),
      cap: (json['cap'] as num).toDouble(),
      rejected: (json['rejected'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['used'] = used;
    map['cap'] = cap;
    map['rejected'] = rejected;
    return map;
  }

  MessageTotalsModel copyWith({
    double? used,
    double? cap,
    double? rejected,
  }) {
    return MessageTotalsModel(
      used: used ?? this.used,
      cap: cap ?? this.cap,
      rejected: rejected ?? this.rejected,
    );
  }

  static List<MessageTotalsModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => MessageTotalsModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `MessageUsageReportModel` from the OpenAPI schema.
class MessageUsageReportModel {
  final String month;
  final String generatedAt;
  final List<ChannelStatusModel> channels;
  final List<MessageUsageRowModel> byKind;
  final MessageTotalsModel totals;

  const MessageUsageReportModel({
    required this.month,
    required this.generatedAt,
    required this.channels,
    required this.byKind,
    required this.totals,
  });

  factory MessageUsageReportModel.fromJson(Map<String, dynamic> json) {
    return MessageUsageReportModel(
      month: json['month'] as String,
      generatedAt: (json['generatedAt'] ?? json['generated_at']) as String,
      channels: (json['channels'] as List<dynamic>).map((e) => ChannelStatusModel.fromJson(e as Map<String, dynamic>)).toList(),
      byKind: ((json['byKind'] ?? json['by_kind']) as List<dynamic>).map((e) => MessageUsageRowModel.fromJson(e as Map<String, dynamic>)).toList(),
      totals: MessageTotalsModel.fromJson(json['totals'] as Map<String, dynamic>),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['month'] = month;
    map['generatedAt'] = generatedAt;
    map['channels'] = channels.map((e) => e.toJson()).toList();
    map['byKind'] = byKind.map((e) => e.toJson()).toList();
    map['totals'] = totals.toJson();
    return map;
  }

  MessageUsageReportModel copyWith({
    String? month,
    String? generatedAt,
    List<ChannelStatusModel>? channels,
    List<MessageUsageRowModel>? byKind,
    MessageTotalsModel? totals,
  }) {
    return MessageUsageReportModel(
      month: month ?? this.month,
      generatedAt: generatedAt ?? this.generatedAt,
      channels: channels ?? this.channels,
      byKind: byKind ?? this.byKind,
      totals: totals ?? this.totals,
    );
  }

  static List<MessageUsageReportModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => MessageUsageReportModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `MessageUsageRowModel` from the OpenAPI schema.
class MessageUsageRowModel {
  final String channel;
  final String kind;
  final String month;
  final double used;
  final double rejected;

  const MessageUsageRowModel({
    required this.channel,
    required this.kind,
    required this.month,
    required this.used,
    required this.rejected,
  });

  factory MessageUsageRowModel.fromJson(Map<String, dynamic> json) {
    return MessageUsageRowModel(
      channel: json['channel'] as String,
      kind: json['kind'] as String,
      month: json['month'] as String,
      used: (json['used'] as num).toDouble(),
      rejected: (json['rejected'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['channel'] = channel;
    map['kind'] = kind;
    map['month'] = month;
    map['used'] = used;
    map['rejected'] = rejected;
    return map;
  }

  MessageUsageRowModel copyWith({
    String? channel,
    String? kind,
    String? month,
    double? used,
    double? rejected,
  }) {
    return MessageUsageRowModel(
      channel: channel ?? this.channel,
      kind: kind ?? this.kind,
      month: month ?? this.month,
      used: used ?? this.used,
      rejected: rejected ?? this.rejected,
    );
  }

  static List<MessageUsageRowModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => MessageUsageRowModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `MoveOrgUnitDto` from the OpenAPI schema.
class MoveOrgUnitDto {
  final String? parentId;

  const MoveOrgUnitDto({
    required this.parentId,
  });

  factory MoveOrgUnitDto.fromJson(Map<String, dynamic> json) {
    return MoveOrgUnitDto(
      parentId: (json['parentId'] ?? json['parent_id']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['parentId'] = parentId;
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
  final int expiresInSeconds;

  const OTPRequestedModel({
    required this.sent,
    required this.expiresInSeconds,
  });

  factory OTPRequestedModel.fromJson(Map<String, dynamic> json) {
    return OTPRequestedModel(
      sent: json['sent'] as bool,
      expiresInSeconds: ((json['expiresInSeconds'] ?? json['expires_in_seconds']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['sent'] = sent;
    map['expiresInSeconds'] = expiresInSeconds;
    return map;
  }

  OTPRequestedModel copyWith({
    bool? sent,
    int? expiresInSeconds,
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

/// `OperationsReportModel` from the OpenAPI schema.
class OperationsReportModel {
  final String generatedAt;
  final DatabaseHealthModel database;
  final QueueHealthModel queue;
  final CostMonitorModel cost;
  final String status;

  const OperationsReportModel({
    required this.generatedAt,
    required this.database,
    required this.queue,
    required this.cost,
    required this.status,
  });

  factory OperationsReportModel.fromJson(Map<String, dynamic> json) {
    return OperationsReportModel(
      generatedAt: (json['generatedAt'] ?? json['generated_at']) as String,
      database: DatabaseHealthModel.fromJson(json['database'] as Map<String, dynamic>),
      queue: QueueHealthModel.fromJson(json['queue'] as Map<String, dynamic>),
      cost: CostMonitorModel.fromJson(json['cost'] as Map<String, dynamic>),
      status: json['status'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['generatedAt'] = generatedAt;
    map['database'] = database.toJson();
    map['queue'] = queue.toJson();
    map['cost'] = cost.toJson();
    map['status'] = status;
    return map;
  }

  OperationsReportModel copyWith({
    String? generatedAt,
    DatabaseHealthModel? database,
    QueueHealthModel? queue,
    CostMonitorModel? cost,
    String? status,
  }) {
    return OperationsReportModel(
      generatedAt: generatedAt ?? this.generatedAt,
      database: database ?? this.database,
      queue: queue ?? this.queue,
      cost: cost ?? this.cost,
      status: status ?? this.status,
    );
  }

  static List<OperationsReportModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => OperationsReportModel.fromJson(e as Map<String, dynamic>))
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
  final String? leaderUserId;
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
    this.leaderUserId,
    required this.isActive,
  });

  factory OrgUnitModel.fromJson(Map<String, dynamic> json) {
    return OrgUnitModel(
      id: json['id'] as String,
      parentId: (json['parent_id'] ?? json['parentId']) as String?,
      level: json['level'] as String,
      name: json['name'] as String,
      code: json['code'] as String?,
      path: json['path'] as String,
      address: json['address'] as String?,
      lat: (json['lat'] as num?)?.toDouble(),
      lng: (json['lng'] as num?)?.toDouble(),
      leaderName: (json['leader_name'] ?? json['leaderName']) as String?,
      leaderPhone: (json['leader_phone'] ?? json['leaderPhone']) as String?,
      leaderUserId: (json['leader_user_id'] ?? json['leaderUserId']) as String?,
      isActive: (json['is_active'] ?? json['isActive']) as bool,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    if (parentId != null) map['parent_id'] = parentId;
    map['level'] = level;
    map['name'] = name;
    if (code != null) map['code'] = code;
    map['path'] = path;
    if (address != null) map['address'] = address;
    if (lat != null) map['lat'] = lat;
    if (lng != null) map['lng'] = lng;
    if (leaderName != null) map['leader_name'] = leaderName;
    if (leaderPhone != null) map['leader_phone'] = leaderPhone;
    if (leaderUserId != null) map['leader_user_id'] = leaderUserId;
    map['is_active'] = isActive;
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
    String? leaderUserId,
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
      leaderUserId: leaderUserId ?? this.leaderUserId,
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
    map['email'] = email;
    map['password'] = password;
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

/// `PersonExportModel` from the OpenAPI schema.
class PersonExportModel {
  final String entity;
  final String exportedAt;
  final String textVersion;
  final Map<String, dynamic> person;
  final List<ConsentEventModel> consent;
  final List<Map<String, dynamic>> stageHistory;
  final List<Map<String, dynamic>> followupTasks;
  final List<Map<String, dynamic>> followupLogs;
  final Map<String, dynamic>? memberRecord;
  final List<Map<String, dynamic>> erasureRequests;

  const PersonExportModel({
    required this.entity,
    required this.exportedAt,
    required this.textVersion,
    required this.person,
    required this.consent,
    required this.stageHistory,
    required this.followupTasks,
    required this.followupLogs,
    required this.memberRecord,
    required this.erasureRequests,
  });

  factory PersonExportModel.fromJson(Map<String, dynamic> json) {
    return PersonExportModel(
      entity: json['entity'] as String,
      exportedAt: (json['exportedAt'] ?? json['exported_at']) as String,
      textVersion: (json['textVersion'] ?? json['text_version']) as String,
      person: json['person'] as Map<String, dynamic>,
      consent: (json['consent'] as List<dynamic>).map((e) => ConsentEventModel.fromJson(e as Map<String, dynamic>)).toList(),
      stageHistory: ((json['stageHistory'] ?? json['stage_history']) as List<dynamic>).map((e) => (e as Map).cast<String, dynamic>()).toList(),
      followupTasks: ((json['followupTasks'] ?? json['followup_tasks']) as List<dynamic>).map((e) => (e as Map).cast<String, dynamic>()).toList(),
      followupLogs: ((json['followupLogs'] ?? json['followup_logs']) as List<dynamic>).map((e) => (e as Map).cast<String, dynamic>()).toList(),
      memberRecord: (json['memberRecord'] ?? json['member_record']) as Map<String, dynamic>?,
      erasureRequests: ((json['erasureRequests'] ?? json['erasure_requests']) as List<dynamic>).map((e) => (e as Map).cast<String, dynamic>()).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['entity'] = entity;
    map['exportedAt'] = exportedAt;
    map['textVersion'] = textVersion;
    map['person'] = person;
    map['consent'] = consent.map((e) => e.toJson()).toList();
    map['stageHistory'] = stageHistory;
    map['followupTasks'] = followupTasks;
    map['followupLogs'] = followupLogs;
    map['memberRecord'] = memberRecord;
    map['erasureRequests'] = erasureRequests;
    return map;
  }

  PersonExportModel copyWith({
    String? entity,
    String? exportedAt,
    String? textVersion,
    Map<String, dynamic>? person,
    List<ConsentEventModel>? consent,
    List<Map<String, dynamic>>? stageHistory,
    List<Map<String, dynamic>>? followupTasks,
    List<Map<String, dynamic>>? followupLogs,
    Map<String, dynamic>? memberRecord,
    List<Map<String, dynamic>>? erasureRequests,
  }) {
    return PersonExportModel(
      entity: entity ?? this.entity,
      exportedAt: exportedAt ?? this.exportedAt,
      textVersion: textVersion ?? this.textVersion,
      person: person ?? this.person,
      consent: consent ?? this.consent,
      stageHistory: stageHistory ?? this.stageHistory,
      followupTasks: followupTasks ?? this.followupTasks,
      followupLogs: followupLogs ?? this.followupLogs,
      memberRecord: memberRecord ?? this.memberRecord,
      erasureRequests: erasureRequests ?? this.erasureRequests,
    );
  }

  static List<PersonExportModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => PersonExportModel.fromJson(e as Map<String, dynamic>))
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
      fullName: (json['full_name'] ?? json['fullName']) as String,
      orgUnitId: (json['org_unit_id'] ?? json['orgUnitId']) as String,
      promotedFromConvertId: (json['promoted_from_convert_id'] ?? json['promotedFromConvertId']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['full_name'] = fullName;
    map['org_unit_id'] = orgUnitId;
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

/// `QueueHealthModel` from the OpenAPI schema.
class QueueHealthModel {
  final double accepted;
  final double conflicts;
  final double conflictPct;
  final double? oldestConflictMinutes;
  final double windowHours;
  final String status;

  const QueueHealthModel({
    required this.accepted,
    required this.conflicts,
    required this.conflictPct,
    required this.oldestConflictMinutes,
    required this.windowHours,
    required this.status,
  });

  factory QueueHealthModel.fromJson(Map<String, dynamic> json) {
    return QueueHealthModel(
      accepted: (json['accepted'] as num).toDouble(),
      conflicts: (json['conflicts'] as num).toDouble(),
      conflictPct: ((json['conflictPct'] ?? json['conflict_pct']) as num).toDouble(),
      oldestConflictMinutes: ((json['oldestConflictMinutes'] ?? json['oldest_conflict_minutes']) as num?)?.toDouble(),
      windowHours: ((json['windowHours'] ?? json['window_hours']) as num).toDouble(),
      status: json['status'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['accepted'] = accepted;
    map['conflicts'] = conflicts;
    map['conflictPct'] = conflictPct;
    map['oldestConflictMinutes'] = oldestConflictMinutes;
    map['windowHours'] = windowHours;
    map['status'] = status;
    return map;
  }

  QueueHealthModel copyWith({
    double? accepted,
    double? conflicts,
    double? conflictPct,
    double? oldestConflictMinutes,
    double? windowHours,
    String? status,
  }) {
    return QueueHealthModel(
      accepted: accepted ?? this.accepted,
      conflicts: conflicts ?? this.conflicts,
      conflictPct: conflictPct ?? this.conflictPct,
      oldestConflictMinutes: oldestConflictMinutes ?? this.oldestConflictMinutes,
      windowHours: windowHours ?? this.windowHours,
      status: status ?? this.status,
    );
  }

  static List<QueueHealthModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => QueueHealthModel.fromJson(e as Map<String, dynamic>))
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
      refreshToken: (json['refreshToken'] ?? json['refresh_token']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['refreshToken'] = refreshToken;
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
      regionId: (json['regionId'] ?? json['region_id']) as String,
      name: json['name'] as String,
      countryName: (json['countryName'] ?? json['country_name']) as String,
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['regionId'] = regionId;
    map['name'] = name;
    map['countryName'] = countryName;
    map['totalConverts'] = totalConverts;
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

/// `RegionKpiModel` from the OpenAPI schema.
class RegionKpiModel {
  final double tractsShared;
  final double tractsOpened;
  final double decisions;
  final double contactedWithin24hPct;
  final double followupCompletionPct;
  final double baptisedWithin6MonthsPct;
  final double plantedWithin6MonthsPct;
  final double neglectedConverts;
  final double activeSoulWinners;
  final double parishesOnboarded;
  final double parishesTotal;
  final double totalConverts;
  final double totalMembers;
  final String regionId;
  final String regionName;
  final double provinces;

  const RegionKpiModel({
    required this.tractsShared,
    required this.tractsOpened,
    required this.decisions,
    required this.contactedWithin24hPct,
    required this.followupCompletionPct,
    required this.baptisedWithin6MonthsPct,
    required this.plantedWithin6MonthsPct,
    required this.neglectedConverts,
    required this.activeSoulWinners,
    required this.parishesOnboarded,
    required this.parishesTotal,
    required this.totalConverts,
    required this.totalMembers,
    required this.regionId,
    required this.regionName,
    required this.provinces,
  });

  factory RegionKpiModel.fromJson(Map<String, dynamic> json) {
    return RegionKpiModel(
      tractsShared: ((json['tractsShared'] ?? json['tracts_shared']) as num).toDouble(),
      tractsOpened: ((json['tractsOpened'] ?? json['tracts_opened']) as num).toDouble(),
      decisions: (json['decisions'] as num).toDouble(),
      contactedWithin24hPct: ((json['contactedWithin24hPct'] ?? json['contacted_within24h_pct']) as num).toDouble(),
      followupCompletionPct: ((json['followupCompletionPct'] ?? json['followup_completion_pct']) as num).toDouble(),
      baptisedWithin6MonthsPct: ((json['baptisedWithin6MonthsPct'] ?? json['baptised_within6_months_pct']) as num).toDouble(),
      plantedWithin6MonthsPct: ((json['plantedWithin6MonthsPct'] ?? json['planted_within6_months_pct']) as num).toDouble(),
      neglectedConverts: ((json['neglectedConverts'] ?? json['neglected_converts']) as num).toDouble(),
      activeSoulWinners: ((json['activeSoulWinners'] ?? json['active_soul_winners']) as num).toDouble(),
      parishesOnboarded: ((json['parishesOnboarded'] ?? json['parishes_onboarded']) as num).toDouble(),
      parishesTotal: ((json['parishesTotal'] ?? json['parishes_total']) as num).toDouble(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toDouble(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toDouble(),
      regionId: (json['regionId'] ?? json['region_id']) as String,
      regionName: (json['regionName'] ?? json['region_name']) as String,
      provinces: (json['provinces'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['tractsShared'] = tractsShared;
    map['tractsOpened'] = tractsOpened;
    map['decisions'] = decisions;
    map['contactedWithin24hPct'] = contactedWithin24hPct;
    map['followupCompletionPct'] = followupCompletionPct;
    map['baptisedWithin6MonthsPct'] = baptisedWithin6MonthsPct;
    map['plantedWithin6MonthsPct'] = plantedWithin6MonthsPct;
    map['neglectedConverts'] = neglectedConverts;
    map['activeSoulWinners'] = activeSoulWinners;
    map['parishesOnboarded'] = parishesOnboarded;
    map['parishesTotal'] = parishesTotal;
    map['totalConverts'] = totalConverts;
    map['totalMembers'] = totalMembers;
    map['regionId'] = regionId;
    map['regionName'] = regionName;
    map['provinces'] = provinces;
    return map;
  }

  RegionKpiModel copyWith({
    double? tractsShared,
    double? tractsOpened,
    double? decisions,
    double? contactedWithin24hPct,
    double? followupCompletionPct,
    double? baptisedWithin6MonthsPct,
    double? plantedWithin6MonthsPct,
    double? neglectedConverts,
    double? activeSoulWinners,
    double? parishesOnboarded,
    double? parishesTotal,
    double? totalConverts,
    double? totalMembers,
    String? regionId,
    String? regionName,
    double? provinces,
  }) {
    return RegionKpiModel(
      tractsShared: tractsShared ?? this.tractsShared,
      tractsOpened: tractsOpened ?? this.tractsOpened,
      decisions: decisions ?? this.decisions,
      contactedWithin24hPct: contactedWithin24hPct ?? this.contactedWithin24hPct,
      followupCompletionPct: followupCompletionPct ?? this.followupCompletionPct,
      baptisedWithin6MonthsPct: baptisedWithin6MonthsPct ?? this.baptisedWithin6MonthsPct,
      plantedWithin6MonthsPct: plantedWithin6MonthsPct ?? this.plantedWithin6MonthsPct,
      neglectedConverts: neglectedConverts ?? this.neglectedConverts,
      activeSoulWinners: activeSoulWinners ?? this.activeSoulWinners,
      parishesOnboarded: parishesOnboarded ?? this.parishesOnboarded,
      parishesTotal: parishesTotal ?? this.parishesTotal,
      totalConverts: totalConverts ?? this.totalConverts,
      totalMembers: totalMembers ?? this.totalMembers,
      regionId: regionId ?? this.regionId,
      regionName: regionName ?? this.regionName,
      provinces: provinces ?? this.provinces,
    );
  }

  static List<RegionKpiModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RegionKpiModel.fromJson(e as Map<String, dynamic>))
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
      regionId: (json['regionId'] ?? json['region_id']) as String,
      name: json['name'] as String,
      provinceCount: ((json['provinceCount'] ?? json['province_count']) as num).toInt(),
      directConverts: ((json['directConverts'] ?? json['direct_converts']) as num).toInt(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toInt(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['regionId'] = regionId;
    map['name'] = name;
    map['provinceCount'] = provinceCount;
    map['directConverts'] = directConverts;
    map['totalConverts'] = totalConverts;
    map['totalMembers'] = totalMembers;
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

/// `RegisterDeviceDto` from the OpenAPI schema.
class RegisterDeviceDto {
  final String token;
  final String platform;

  const RegisterDeviceDto({
    required this.token,
    required this.platform,
  });

  factory RegisterDeviceDto.fromJson(Map<String, dynamic> json) {
    return RegisterDeviceDto(
      token: json['token'] as String,
      platform: json['platform'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['token'] = token;
    map['platform'] = platform;
    return map;
  }

  RegisterDeviceDto copyWith({
    String? token,
    String? platform,
  }) {
    return RegisterDeviceDto(
      token: token ?? this.token,
      platform: platform ?? this.platform,
    );
  }

  static List<RegisterDeviceDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RegisterDeviceDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `RegisterDeviceResult` from the OpenAPI schema.
class RegisterDeviceResult {
  final bool ok;
  final String outcome;

  const RegisterDeviceResult({
    required this.ok,
    required this.outcome,
  });

  factory RegisterDeviceResult.fromJson(Map<String, dynamic> json) {
    return RegisterDeviceResult(
      ok: json['ok'] as bool,
      outcome: json['outcome'] as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['ok'] = ok;
    map['outcome'] = outcome;
    return map;
  }

  RegisterDeviceResult copyWith({
    bool? ok,
    String? outcome,
  }) {
    return RegisterDeviceResult(
      ok: ok ?? this.ok,
      outcome: outcome ?? this.outcome,
    );
  }

  static List<RegisterDeviceResult> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RegisterDeviceResult.fromJson(e as Map<String, dynamic>))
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
    map['phone'] = phone;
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

/// `RetentionCandidateModel` from the OpenAPI schema.
class RetentionCandidateModel {
  final String table;
  final double retainDays;
  final double candidates;

  const RetentionCandidateModel({
    required this.table,
    required this.retainDays,
    required this.candidates,
  });

  factory RetentionCandidateModel.fromJson(Map<String, dynamic> json) {
    return RetentionCandidateModel(
      table: json['table'] as String,
      retainDays: ((json['retainDays'] ?? json['retain_days']) as num).toDouble(),
      candidates: (json['candidates'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['table'] = table;
    map['retainDays'] = retainDays;
    map['candidates'] = candidates;
    return map;
  }

  RetentionCandidateModel copyWith({
    String? table,
    double? retainDays,
    double? candidates,
  }) {
    return RetentionCandidateModel(
      table: table ?? this.table,
      retainDays: retainDays ?? this.retainDays,
      candidates: candidates ?? this.candidates,
    );
  }

  static List<RetentionCandidateModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RetentionCandidateModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `RetentionPolicyModel` from the OpenAPI schema.
class RetentionPolicyModel {
  final String tableName;
  final double retainDays;
  final bool onlyInactive;
  final String rationale;
  final String updatedAt;

  const RetentionPolicyModel({
    required this.tableName,
    required this.retainDays,
    required this.onlyInactive,
    required this.rationale,
    required this.updatedAt,
  });

  factory RetentionPolicyModel.fromJson(Map<String, dynamic> json) {
    return RetentionPolicyModel(
      tableName: (json['table_name'] ?? json['tableName']) as String,
      retainDays: ((json['retain_days'] ?? json['retainDays']) as num).toDouble(),
      onlyInactive: (json['only_inactive'] ?? json['onlyInactive']) as bool,
      rationale: json['rationale'] as String,
      updatedAt: (json['updated_at'] ?? json['updatedAt']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['table_name'] = tableName;
    map['retain_days'] = retainDays;
    map['only_inactive'] = onlyInactive;
    map['rationale'] = rationale;
    map['updated_at'] = updatedAt;
    return map;
  }

  RetentionPolicyModel copyWith({
    String? tableName,
    double? retainDays,
    bool? onlyInactive,
    String? rationale,
    String? updatedAt,
  }) {
    return RetentionPolicyModel(
      tableName: tableName ?? this.tableName,
      retainDays: retainDays ?? this.retainDays,
      onlyInactive: onlyInactive ?? this.onlyInactive,
      rationale: rationale ?? this.rationale,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static List<RetentionPolicyModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => RetentionPolicyModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `SecurityProblemModel` from the OpenAPI schema.
class SecurityProblemModel {
  final String key;
  final String problem;
  final bool fatalInProduction;

  const SecurityProblemModel({
    required this.key,
    required this.problem,
    required this.fatalInProduction,
  });

  factory SecurityProblemModel.fromJson(Map<String, dynamic> json) {
    return SecurityProblemModel(
      key: json['key'] as String,
      problem: json['problem'] as String,
      fatalInProduction: (json['fatalInProduction'] ?? json['fatal_in_production']) as bool,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['key'] = key;
    map['problem'] = problem;
    map['fatalInProduction'] = fatalInProduction;
    return map;
  }

  SecurityProblemModel copyWith({
    String? key,
    String? problem,
    bool? fatalInProduction,
  }) {
    return SecurityProblemModel(
      key: key ?? this.key,
      problem: problem ?? this.problem,
      fatalInProduction: fatalInProduction ?? this.fatalInProduction,
    );
  }

  static List<SecurityProblemModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SecurityProblemModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `SecuritySettingModel` from the OpenAPI schema.
class SecuritySettingModel {
  final String key;
  final String value;
  final String updatedAt;

  const SecuritySettingModel({
    required this.key,
    required this.value,
    required this.updatedAt,
  });

  factory SecuritySettingModel.fromJson(Map<String, dynamic> json) {
    return SecuritySettingModel(
      key: json['key'] as String,
      value: json['value'] as String,
      updatedAt: (json['updatedAt'] ?? json['updated_at']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['key'] = key;
    map['value'] = value;
    map['updatedAt'] = updatedAt;
    return map;
  }

  SecuritySettingModel copyWith({
    String? key,
    String? value,
    String? updatedAt,
  }) {
    return SecuritySettingModel(
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static List<SecuritySettingModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SecuritySettingModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `SecuritySettingsModel` from the OpenAPI schema.
class SecuritySettingsModel {
  final List<SecuritySettingModel> settings;
  final List<SecurityProblemModel> problems;

  const SecuritySettingsModel({
    required this.settings,
    required this.problems,
  });

  factory SecuritySettingsModel.fromJson(Map<String, dynamic> json) {
    return SecuritySettingsModel(
      settings: (json['settings'] as List<dynamic>).map((e) => SecuritySettingModel.fromJson(e as Map<String, dynamic>)).toList(),
      problems: (json['problems'] as List<dynamic>).map((e) => SecurityProblemModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['settings'] = settings.map((e) => e.toJson()).toList();
    map['problems'] = problems.map((e) => e.toJson()).toList();
    return map;
  }

  SecuritySettingsModel copyWith({
    List<SecuritySettingModel>? settings,
    List<SecurityProblemModel>? problems,
  }) {
    return SecuritySettingsModel(
      settings: settings ?? this.settings,
      problems: problems ?? this.problems,
    );
  }

  static List<SecuritySettingsModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SecuritySettingsModel.fromJson(e as Map<String, dynamic>))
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
      orgUnitId: (json['orgUnitId'] ?? json['org_unit_id']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['name'] = name;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    map['role'] = role;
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

/// `ShareTractDto` from the OpenAPI schema.
class ShareTractDto {
  final String channel;
  final String? orgUnitId;
  final String? baseUrl;

  const ShareTractDto({
    required this.channel,
    this.orgUnitId,
    this.baseUrl,
  });

  factory ShareTractDto.fromJson(Map<String, dynamic> json) {
    return ShareTractDto(
      channel: json['channel'] as String,
      orgUnitId: (json['orgUnitId'] ?? json['org_unit_id']) as String?,
      baseUrl: (json['baseUrl'] ?? json['base_url']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['channel'] = channel;
    if (orgUnitId != null) map['orgUnitId'] = orgUnitId;
    if (baseUrl != null) map['baseUrl'] = baseUrl;
    return map;
  }

  ShareTractDto copyWith({
    String? channel,
    String? orgUnitId,
    String? baseUrl,
  }) {
    return ShareTractDto(
      channel: channel ?? this.channel,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      baseUrl: baseUrl ?? this.baseUrl,
    );
  }

  static List<ShareTractDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => ShareTractDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `StageCountModel` from the OpenAPI schema.
class StageCountModel {
  final String stage;
  final int count;

  const StageCountModel({
    required this.stage,
    required this.count,
  });

  factory StageCountModel.fromJson(Map<String, dynamic> json) {
    return StageCountModel(
      stage: json['stage'] as String,
      count: (json['count'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['stage'] = stage;
    map['count'] = count;
    return map;
  }

  StageCountModel copyWith({
    String? stage,
    int? count,
  }) {
    return StageCountModel(
      stage: stage ?? this.stage,
      count: count ?? this.count,
    );
  }

  static List<StageCountModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => StageCountModel.fromJson(e as Map<String, dynamic>))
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
      fromStage: (json['from_stage'] ?? json['fromStage']) as String,
      toStage: (json['to_stage'] ?? json['toStage']) as String,
      note: json['note'] as String?,
      changedAt: (json['changed_at'] ?? json['changedAt']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['from_stage'] = fromStage;
    map['to_stage'] = toStage;
    if (note != null) map['note'] = note;
    map['changed_at'] = changedAt;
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
    map['stage'] = stage;
    map['count'] = count;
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

/// `SyncBatchResultModel` from the OpenAPI schema.
class SyncBatchResultModel {
  final int received;
  final int stored;
  final int failed;
  final List<BatchItemResultModel> results;

  const SyncBatchResultModel({
    required this.received,
    required this.stored,
    required this.failed,
    required this.results,
  });

  factory SyncBatchResultModel.fromJson(Map<String, dynamic> json) {
    return SyncBatchResultModel(
      received: (json['received'] as num).toInt(),
      stored: (json['stored'] as num).toInt(),
      failed: (json['failed'] as num).toInt(),
      results: (json['results'] as List<dynamic>).map((e) => BatchItemResultModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['received'] = received;
    map['stored'] = stored;
    map['failed'] = failed;
    map['results'] = results.map((e) => e.toJson()).toList();
    return map;
  }

  SyncBatchResultModel copyWith({
    int? received,
    int? stored,
    int? failed,
    List<BatchItemResultModel>? results,
  }) {
    return SyncBatchResultModel(
      received: received ?? this.received,
      stored: stored ?? this.stored,
      failed: failed ?? this.failed,
      results: results ?? this.results,
    );
  }

  static List<SyncBatchResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SyncBatchResultModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `SyncConflictModel` from the OpenAPI schema.
class SyncConflictModel {
  final String id;
  final String entity;
  final String entityId;
  final int? clientVersion;
  final int serverVersion;
  final Map<String, dynamic> fields;
  final String? actorUserId;
  final String createdAt;

  const SyncConflictModel({
    required this.id,
    required this.entity,
    required this.entityId,
    required this.clientVersion,
    required this.serverVersion,
    required this.fields,
    required this.actorUserId,
    required this.createdAt,
  });

  factory SyncConflictModel.fromJson(Map<String, dynamic> json) {
    return SyncConflictModel(
      id: json['id'] as String,
      entity: json['entity'] as String,
      entityId: (json['entity_id'] ?? json['entityId']) as String,
      clientVersion: ((json['client_version'] ?? json['clientVersion']) as num?)?.toInt(),
      serverVersion: ((json['server_version'] ?? json['serverVersion']) as num).toInt(),
      fields: json['fields'] as Map<String, dynamic>,
      actorUserId: (json['actor_user_id'] ?? json['actorUserId']) as String?,
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['entity'] = entity;
    map['entity_id'] = entityId;
    map['client_version'] = clientVersion;
    map['server_version'] = serverVersion;
    map['fields'] = fields;
    map['actor_user_id'] = actorUserId;
    map['created_at'] = createdAt;
    return map;
  }

  SyncConflictModel copyWith({
    String? id,
    String? entity,
    String? entityId,
    int? clientVersion,
    int? serverVersion,
    Map<String, dynamic>? fields,
    String? actorUserId,
    String? createdAt,
  }) {
    return SyncConflictModel(
      id: id ?? this.id,
      entity: entity ?? this.entity,
      entityId: entityId ?? this.entityId,
      clientVersion: clientVersion ?? this.clientVersion,
      serverVersion: serverVersion ?? this.serverVersion,
      fields: fields ?? this.fields,
      actorUserId: actorUserId ?? this.actorUserId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static List<SyncConflictModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SyncConflictModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `SyncStatusModel` from the OpenAPI schema.
class SyncStatusModel {
  final bool reachable;
  final String serverTime;
  final int openConflicts;
  final int maxBatch;
  final String contractVersion;

  const SyncStatusModel({
    required this.reachable,
    required this.serverTime,
    required this.openConflicts,
    required this.maxBatch,
    required this.contractVersion,
  });

  factory SyncStatusModel.fromJson(Map<String, dynamic> json) {
    return SyncStatusModel(
      reachable: json['reachable'] as bool,
      serverTime: (json['serverTime'] ?? json['server_time']) as String,
      openConflicts: ((json['openConflicts'] ?? json['open_conflicts']) as num).toInt(),
      maxBatch: ((json['maxBatch'] ?? json['max_batch']) as num).toInt(),
      contractVersion: (json['contractVersion'] ?? json['contract_version']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['reachable'] = reachable;
    map['serverTime'] = serverTime;
    map['openConflicts'] = openConflicts;
    map['maxBatch'] = maxBatch;
    map['contractVersion'] = contractVersion;
    return map;
  }

  SyncStatusModel copyWith({
    bool? reachable,
    String? serverTime,
    int? openConflicts,
    int? maxBatch,
    String? contractVersion,
  }) {
    return SyncStatusModel(
      reachable: reachable ?? this.reachable,
      serverTime: serverTime ?? this.serverTime,
      openConflicts: openConflicts ?? this.openConflicts,
      maxBatch: maxBatch ?? this.maxBatch,
      contractVersion: contractVersion ?? this.contractVersion,
    );
  }

  static List<SyncStatusModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => SyncStatusModel.fromJson(e as Map<String, dynamic>))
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
      accessToken: (json['accessToken'] ?? json['access_token']) as String,
      refreshToken: (json['refreshToken'] ?? json['refresh_token']) as String,
      expiresIn: ((json['expiresIn'] ?? json['expires_in']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['accessToken'] = accessToken;
    map['refreshToken'] = refreshToken;
    map['expiresIn'] = expiresIn;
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

/// `TractAnalyticsModel` from the OpenAPI schema.
class TractAnalyticsModel {
  final int shares;
  final int opens;
  final int openRate;
  final List<TractChannelStatModel> byChannel;
  final List<TractStatModel> byTract;

  const TractAnalyticsModel({
    required this.shares,
    required this.opens,
    required this.openRate,
    required this.byChannel,
    required this.byTract,
  });

  factory TractAnalyticsModel.fromJson(Map<String, dynamic> json) {
    return TractAnalyticsModel(
      shares: (json['shares'] as num).toInt(),
      opens: (json['opens'] as num).toInt(),
      openRate: ((json['openRate'] ?? json['open_rate']) as num).toInt(),
      byChannel: ((json['byChannel'] ?? json['by_channel']) as List<dynamic>).map((e) => TractChannelStatModel.fromJson(e as Map<String, dynamic>)).toList(),
      byTract: ((json['byTract'] ?? json['by_tract']) as List<dynamic>).map((e) => TractStatModel.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['shares'] = shares;
    map['opens'] = opens;
    map['openRate'] = openRate;
    map['byChannel'] = byChannel.map((e) => e.toJson()).toList();
    map['byTract'] = byTract.map((e) => e.toJson()).toList();
    return map;
  }

  TractAnalyticsModel copyWith({
    int? shares,
    int? opens,
    int? openRate,
    List<TractChannelStatModel>? byChannel,
    List<TractStatModel>? byTract,
  }) {
    return TractAnalyticsModel(
      shares: shares ?? this.shares,
      opens: opens ?? this.opens,
      openRate: openRate ?? this.openRate,
      byChannel: byChannel ?? this.byChannel,
      byTract: byTract ?? this.byTract,
    );
  }

  static List<TractAnalyticsModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => TractAnalyticsModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `TractChannelStatModel` from the OpenAPI schema.
class TractChannelStatModel {
  final String channel;
  final int shares;
  final int opens;

  const TractChannelStatModel({
    required this.channel,
    required this.shares,
    required this.opens,
  });

  factory TractChannelStatModel.fromJson(Map<String, dynamic> json) {
    return TractChannelStatModel(
      channel: json['channel'] as String,
      shares: (json['shares'] as num).toInt(),
      opens: (json['opens'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['channel'] = channel;
    map['shares'] = shares;
    map['opens'] = opens;
    return map;
  }

  TractChannelStatModel copyWith({
    String? channel,
    int? shares,
    int? opens,
  }) {
    return TractChannelStatModel(
      channel: channel ?? this.channel,
      shares: shares ?? this.shares,
      opens: opens ?? this.opens,
    );
  }

  static List<TractChannelStatModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => TractChannelStatModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `TractModel` from the OpenAPI schema.
class TractModel {
  final String id;
  final String title;
  final String language;
  final String kind;
  final String? body;
  final String? mediaUrl;
  final String? thumbnailUrl;
  final bool isPublished;
  final String createdAt;
  final String updatedAt;

  const TractModel({
    required this.id,
    required this.title,
    required this.language,
    required this.kind,
    this.body,
    this.mediaUrl,
    this.thumbnailUrl,
    required this.isPublished,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TractModel.fromJson(Map<String, dynamic> json) {
    return TractModel(
      id: json['id'] as String,
      title: json['title'] as String,
      language: json['language'] as String,
      kind: json['kind'] as String,
      body: json['body'] as String?,
      mediaUrl: (json['media_url'] ?? json['mediaUrl']) as String?,
      thumbnailUrl: (json['thumbnail_url'] ?? json['thumbnailUrl']) as String?,
      isPublished: (json['is_published'] ?? json['isPublished']) as bool,
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
      updatedAt: (json['updated_at'] ?? json['updatedAt']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['title'] = title;
    map['language'] = language;
    map['kind'] = kind;
    if (body != null) map['body'] = body;
    if (mediaUrl != null) map['media_url'] = mediaUrl;
    if (thumbnailUrl != null) map['thumbnail_url'] = thumbnailUrl;
    map['is_published'] = isPublished;
    map['created_at'] = createdAt;
    map['updated_at'] = updatedAt;
    return map;
  }

  TractModel copyWith({
    String? id,
    String? title,
    String? language,
    String? kind,
    String? body,
    String? mediaUrl,
    String? thumbnailUrl,
    bool? isPublished,
    String? createdAt,
    String? updatedAt,
  }) {
    return TractModel(
      id: id ?? this.id,
      title: title ?? this.title,
      language: language ?? this.language,
      kind: kind ?? this.kind,
      body: body ?? this.body,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      isPublished: isPublished ?? this.isPublished,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static List<TractModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => TractModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `TractShareModel` from the OpenAPI schema.
class TractShareModel {
  final String id;
  final String tractId;
  final String tractTitle;
  final String channel;
  final String trackableLink;
  final String shareToken;
  final int opens;
  final String orgUnitId;
  final String createdAt;
  final String? shareLink;
  final String shareText;

  const TractShareModel({
    required this.id,
    required this.tractId,
    required this.tractTitle,
    required this.channel,
    required this.trackableLink,
    required this.shareToken,
    required this.opens,
    required this.orgUnitId,
    required this.createdAt,
    this.shareLink,
    required this.shareText,
  });

  factory TractShareModel.fromJson(Map<String, dynamic> json) {
    return TractShareModel(
      id: json['id'] as String,
      tractId: (json['tract_id'] ?? json['tractId']) as String,
      tractTitle: (json['tract_title'] ?? json['tractTitle']) as String,
      channel: json['channel'] as String,
      trackableLink: (json['trackable_link'] ?? json['trackableLink']) as String,
      shareToken: (json['share_token'] ?? json['shareToken']) as String,
      opens: (json['opens'] as num).toInt(),
      orgUnitId: (json['org_unit_id'] ?? json['orgUnitId']) as String,
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
      shareLink: (json['share_link'] ?? json['shareLink']) as String?,
      shareText: (json['share_text'] ?? json['shareText']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['tract_id'] = tractId;
    map['tract_title'] = tractTitle;
    map['channel'] = channel;
    map['trackable_link'] = trackableLink;
    map['share_token'] = shareToken;
    map['opens'] = opens;
    map['org_unit_id'] = orgUnitId;
    map['created_at'] = createdAt;
    if (shareLink != null) map['share_link'] = shareLink;
    map['share_text'] = shareText;
    return map;
  }

  TractShareModel copyWith({
    String? id,
    String? tractId,
    String? tractTitle,
    String? channel,
    String? trackableLink,
    String? shareToken,
    int? opens,
    String? orgUnitId,
    String? createdAt,
    String? shareLink,
    String? shareText,
  }) {
    return TractShareModel(
      id: id ?? this.id,
      tractId: tractId ?? this.tractId,
      tractTitle: tractTitle ?? this.tractTitle,
      channel: channel ?? this.channel,
      trackableLink: trackableLink ?? this.trackableLink,
      shareToken: shareToken ?? this.shareToken,
      opens: opens ?? this.opens,
      orgUnitId: orgUnitId ?? this.orgUnitId,
      createdAt: createdAt ?? this.createdAt,
      shareLink: shareLink ?? this.shareLink,
      shareText: shareText ?? this.shareText,
    );
  }

  static List<TractShareModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => TractShareModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `TractStatModel` from the OpenAPI schema.
class TractStatModel {
  final String tractId;
  final String title;
  final int shares;
  final int opens;

  const TractStatModel({
    required this.tractId,
    required this.title,
    required this.shares,
    required this.opens,
  });

  factory TractStatModel.fromJson(Map<String, dynamic> json) {
    return TractStatModel(
      tractId: (json['tractId'] ?? json['tract_id']) as String,
      title: json['title'] as String,
      shares: (json['shares'] as num).toInt(),
      opens: (json['opens'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['tractId'] = tractId;
    map['title'] = title;
    map['shares'] = shares;
    map['opens'] = opens;
    return map;
  }

  TractStatModel copyWith({
    String? tractId,
    String? title,
    int? shares,
    int? opens,
  }) {
    return TractStatModel(
      tractId: tractId ?? this.tractId,
      title: title ?? this.title,
      shares: shares ?? this.shares,
      opens: opens ?? this.opens,
    );
  }

  static List<TractStatModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => TractStatModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UnitChildRowModel` from the OpenAPI schema.
class UnitChildRowModel {
  final String unitId;
  final String name;
  final String level;
  final String path;
  final bool isSelf;
  final int directConverts;
  final int totalConverts;
  final int directMembers;
  final int totalMembers;

  const UnitChildRowModel({
    required this.unitId,
    required this.name,
    required this.level,
    required this.path,
    required this.isSelf,
    required this.directConverts,
    required this.totalConverts,
    required this.directMembers,
    required this.totalMembers,
  });

  factory UnitChildRowModel.fromJson(Map<String, dynamic> json) {
    return UnitChildRowModel(
      unitId: (json['unitId'] ?? json['unit_id']) as String,
      name: json['name'] as String,
      level: json['level'] as String,
      path: json['path'] as String,
      isSelf: (json['isSelf'] ?? json['is_self']) as bool,
      directConverts: ((json['directConverts'] ?? json['direct_converts']) as num).toInt(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toInt(),
      directMembers: ((json['directMembers'] ?? json['direct_members']) as num).toInt(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['unitId'] = unitId;
    map['name'] = name;
    map['level'] = level;
    map['path'] = path;
    map['isSelf'] = isSelf;
    map['directConverts'] = directConverts;
    map['totalConverts'] = totalConverts;
    map['directMembers'] = directMembers;
    map['totalMembers'] = totalMembers;
    return map;
  }

  UnitChildRowModel copyWith({
    String? unitId,
    String? name,
    String? level,
    String? path,
    bool? isSelf,
    int? directConverts,
    int? totalConverts,
    int? directMembers,
    int? totalMembers,
  }) {
    return UnitChildRowModel(
      unitId: unitId ?? this.unitId,
      name: name ?? this.name,
      level: level ?? this.level,
      path: path ?? this.path,
      isSelf: isSelf ?? this.isSelf,
      directConverts: directConverts ?? this.directConverts,
      totalConverts: totalConverts ?? this.totalConverts,
      directMembers: directMembers ?? this.directMembers,
      totalMembers: totalMembers ?? this.totalMembers,
    );
  }

  static List<UnitChildRowModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UnitChildRowModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UnitStatsModel` from the OpenAPI schema.
class UnitStatsModel {
  final String unitId;
  final String level;
  final String name;
  final String path;
  final int directConverts;
  final int totalConverts;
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
      unitId: (json['unitId'] ?? json['unit_id'] ?? json['id']) as String,
      level: json['level'] as String,
      name: json['name'] as String,
      path: json['path'] as String,
      directConverts: ((json['directConverts'] ?? json['direct_converts']) as num).toInt(),
      totalConverts: ((json['totalConverts'] ?? json['total_converts']) as num).toInt(),
      directMembers: ((json['directMembers'] ?? json['direct_members']) as num).toInt(),
      totalMembers: ((json['totalMembers'] ?? json['total_members']) as num).toInt(),
      byStage: (json['byStage'] ?? json['by_stage']) as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['unitId'] = unitId;
    map['level'] = level;
    map['name'] = name;
    map['path'] = path;
    map['directConverts'] = directConverts;
    map['totalConverts'] = totalConverts;
    map['directMembers'] = directMembers;
    map['totalMembers'] = totalMembers;
    if (byStage != null) map['byStage'] = byStage;
    return map;
  }

  UnitStatsModel copyWith({
    String? unitId,
    String? level,
    String? name,
    String? path,
    int? directConverts,
    int? totalConverts,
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

/// `UnlockResultModel` from the OpenAPI schema.
class UnlockResultModel {
  final String userId;
  final bool ok;
  final double clearedFailures;

  const UnlockResultModel({
    required this.userId,
    required this.ok,
    required this.clearedFailures,
  });

  factory UnlockResultModel.fromJson(Map<String, dynamic> json) {
    return UnlockResultModel(
      userId: (json['userId'] ?? json['user_id']) as String,
      ok: json['ok'] as bool,
      clearedFailures: ((json['clearedFailures'] ?? json['cleared_failures']) as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['userId'] = userId;
    map['ok'] = ok;
    map['clearedFailures'] = clearedFailures;
    return map;
  }

  UnlockResultModel copyWith({
    String? userId,
    bool? ok,
    double? clearedFailures,
  }) {
    return UnlockResultModel(
      userId: userId ?? this.userId,
      ok: ok ?? this.ok,
      clearedFailures: clearedFailures ?? this.clearedFailures,
    );
  }

  static List<UnlockResultModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UnlockResultModel.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UpdateCheckModel` from the OpenAPI schema.
class UpdateCheckModel {
  final String platform;
  final String latestVersion;
  final double latestBuild;
  final String minimumVersion;
  final bool updateAvailable;
  final bool updateRequired;
  final String url;
  final String notes;
  final String publishedAt;
  final double? sizeBytes;
  final String? sha256;
  final String checkedVersion;
  final double? checkedBuild;

  const UpdateCheckModel({
    required this.platform,
    required this.latestVersion,
    required this.latestBuild,
    required this.minimumVersion,
    required this.updateAvailable,
    required this.updateRequired,
    required this.url,
    required this.notes,
    required this.publishedAt,
    this.sizeBytes,
    this.sha256,
    required this.checkedVersion,
    this.checkedBuild,
  });

  factory UpdateCheckModel.fromJson(Map<String, dynamic> json) {
    return UpdateCheckModel(
      platform: json['platform'] as String,
      latestVersion: (json['latestVersion'] ?? json['latest_version']) as String,
      latestBuild: ((json['latestBuild'] ?? json['latest_build']) as num).toDouble(),
      minimumVersion: (json['minimumVersion'] ?? json['minimum_version']) as String,
      updateAvailable: (json['updateAvailable'] ?? json['update_available']) as bool,
      updateRequired: (json['updateRequired'] ?? json['update_required']) as bool,
      url: json['url'] as String,
      notes: json['notes'] as String,
      publishedAt: (json['publishedAt'] ?? json['published_at']) as String,
      sizeBytes: ((json['sizeBytes'] ?? json['size_bytes']) as num?)?.toDouble(),
      sha256: json['sha256'] as String?,
      checkedVersion: (json['checkedVersion'] ?? json['checked_version']) as String,
      checkedBuild: ((json['checkedBuild'] ?? json['checked_build']) as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['platform'] = platform;
    map['latestVersion'] = latestVersion;
    map['latestBuild'] = latestBuild;
    map['minimumVersion'] = minimumVersion;
    map['updateAvailable'] = updateAvailable;
    map['updateRequired'] = updateRequired;
    map['url'] = url;
    map['notes'] = notes;
    map['publishedAt'] = publishedAt;
    if (sizeBytes != null) map['sizeBytes'] = sizeBytes;
    if (sha256 != null) map['sha256'] = sha256;
    map['checkedVersion'] = checkedVersion;
    if (checkedBuild != null) map['checkedBuild'] = checkedBuild;
    return map;
  }

  UpdateCheckModel copyWith({
    String? platform,
    String? latestVersion,
    double? latestBuild,
    String? minimumVersion,
    bool? updateAvailable,
    bool? updateRequired,
    String? url,
    String? notes,
    String? publishedAt,
    double? sizeBytes,
    String? sha256,
    String? checkedVersion,
    double? checkedBuild,
  }) {
    return UpdateCheckModel(
      platform: platform ?? this.platform,
      latestVersion: latestVersion ?? this.latestVersion,
      latestBuild: latestBuild ?? this.latestBuild,
      minimumVersion: minimumVersion ?? this.minimumVersion,
      updateAvailable: updateAvailable ?? this.updateAvailable,
      updateRequired: updateRequired ?? this.updateRequired,
      url: url ?? this.url,
      notes: notes ?? this.notes,
      publishedAt: publishedAt ?? this.publishedAt,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      sha256: sha256 ?? this.sha256,
      checkedVersion: checkedVersion ?? this.checkedVersion,
      checkedBuild: checkedBuild ?? this.checkedBuild,
    );
  }

  static List<UpdateCheckModel> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UpdateCheckModel.fromJson(e as Map<String, dynamic>))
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
  final int? version;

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
    this.version,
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
      version: (json['version'] as num?)?.toInt(),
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
    int? version,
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
      version: version ?? this.version,
    );
  }

  static List<UpdateConvertDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UpdateConvertDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UpdateFeatureDto` from the OpenAPI schema.
class UpdateFeatureDto {
  final String? status;
  final String? shippedIn;
  final String? adminNote;

  const UpdateFeatureDto({
    this.status,
    this.shippedIn,
    this.adminNote,
  });

  factory UpdateFeatureDto.fromJson(Map<String, dynamic> json) {
    return UpdateFeatureDto(
      status: json['status'] as String?,
      shippedIn: (json['shippedIn'] ?? json['shipped_in']) as String?,
      adminNote: (json['adminNote'] ?? json['admin_note']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (status != null) map['status'] = status;
    if (shippedIn != null) map['shippedIn'] = shippedIn;
    if (adminNote != null) map['adminNote'] = adminNote;
    return map;
  }

  UpdateFeatureDto copyWith({
    String? status,
    String? shippedIn,
    String? adminNote,
  }) {
    return UpdateFeatureDto(
      status: status ?? this.status,
      shippedIn: shippedIn ?? this.shippedIn,
      adminNote: adminNote ?? this.adminNote,
    );
  }

  static List<UpdateFeatureDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UpdateFeatureDto.fromJson(e as Map<String, dynamic>))
          .toList();
}

/// `UpdateFeedbackDto` from the OpenAPI schema.
class UpdateFeedbackDto {
  final String? status;
  final String? adminNote;

  const UpdateFeedbackDto({
    this.status,
    this.adminNote,
  });

  factory UpdateFeedbackDto.fromJson(Map<String, dynamic> json) {
    return UpdateFeedbackDto(
      status: json['status'] as String?,
      adminNote: (json['adminNote'] ?? json['admin_note']) as String?,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    if (status != null) map['status'] = status;
    if (adminNote != null) map['adminNote'] = adminNote;
    return map;
  }

  UpdateFeedbackDto copyWith({
    String? status,
    String? adminNote,
  }) {
    return UpdateFeedbackDto(
      status: status ?? this.status,
      adminNote: adminNote ?? this.adminNote,
    );
  }

  static List<UpdateFeedbackDto> listFromJson(dynamic json) =>
      (json as List<dynamic>? ?? const <dynamic>[])
          .map((e) => UpdateFeedbackDto.fromJson(e as Map<String, dynamic>))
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
  final int? version;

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
    this.version,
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
      version: (json['version'] as num?)?.toInt(),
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
    int? version,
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
      version: version ?? this.version,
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
  final String? leaderUserId;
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
    this.leaderUserId,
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
      leaderUserId: (json['leaderUserId'] ?? json['leader_user_id']) as String?,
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
    String? leaderUserId,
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
      leaderUserId: leaderUserId ?? this.leaderUserId,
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
      orgUnitId: (json['org_unit_id'] ?? json['orgUnitId']) as String?,
      language: json['language'] as String?,
      isActive: (json['is_active'] ?? json['isActive']) as bool,
      lastLoginAt: (json['last_login_at'] ?? json['lastLoginAt']) as String?,
      createdAt: (json['created_at'] ?? json['createdAt']) as String,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{};
    map['id'] = id;
    map['name'] = name;
    if (phone != null) map['phone'] = phone;
    if (email != null) map['email'] = email;
    map['role'] = role;
    if (orgUnitId != null) map['org_unit_id'] = orgUnitId;
    if (language != null) map['language'] = language;
    map['is_active'] = isActive;
    if (lastLoginAt != null) map['last_login_at'] = lastLoginAt;
    map['created_at'] = createdAt;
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
    map['live'] = live.toJson();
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
    map['phone'] = phone;
    map['code'] = code;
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

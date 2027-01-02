import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';

/**
 * Response contracts for the OpenAPI document.
 *
 * These classes exist so the generated Dart client can be typed instead of
 * returning `dynamic`: they are documentation only, and the services return plain
 * objects shaped like them. Keep them in sync with the SQL projections.
 */

export class ConvertModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'Grace Adeyemi' })
  full_name: string;

  @ApiPropertyOptional({ example: '+2348012345678', nullable: true })
  phone?: string | null;

  @ApiPropertyOptional({ enum: ['male', 'female'], nullable: true })
  gender?: string | null;

  @ApiPropertyOptional({ nullable: true })
  age_range?: string | null;

  @ApiPropertyOptional({ nullable: true })
  address?: string | null;

  @ApiProperty({ example: 'New Convert' })
  stage: string;

  @ApiProperty({ example: 'active' })
  status: string;

  @ApiProperty({
    type: 'integer',
    example: 1,
    description:
      'Edit version (Phase 4.2); echo it back on update to detect conflicts',
  })
  version: number;

  @ApiProperty({ format: 'uuid' })
  owner_org_unit_id: string;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  assigned_parish_id?: string | null;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  assigned_followup_user_id?: string | null;

  @ApiProperty({ example: '2026-01-31' })
  decision_date: string;

  @ApiPropertyOptional({ nullable: true })
  language?: string | null;

  @ApiPropertyOptional({ nullable: true })
  notes?: string | null;

  @ApiProperty({ example: true })
  consent_given: boolean;

  @ApiProperty({ example: '2026-01-31T10:00:00.000Z' })
  created_at: string;

  @ApiProperty({ example: '2026-01-31T10:00:00.000Z' })
  updated_at: string;

  @ApiPropertyOptional({ nullable: true, description: 'Owning unit name' })
  owner_unit_name?: string | null;

  @ApiPropertyOptional({
    format: 'uuid',
    nullable: true,
    description: 'User who added this decision (set server-side at creation)',
  })
  registered_by_user_id?: string | null;

  @ApiPropertyOptional({
    nullable: true,
    description:
      'Display name of the user who added this decision, so every leader in scope can see who registered it',
  })
  registered_by_name?: string | null;

  @ApiPropertyOptional({
    nullable: true,
    description:
      'Name of the person assigned to follow this decision up (visible to the assignee and to everyone above them)',
  })
  assigned_followup_user_name?: string | null;
}

export class MemberModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'Grace Adeyemi' })
  full_name: string;

  @ApiPropertyOptional({ nullable: true })
  phone?: string | null;

  @ApiPropertyOptional({ nullable: true })
  email?: string | null;

  @ApiPropertyOptional({ enum: ['male', 'female'], nullable: true })
  gender?: string | null;

  @ApiPropertyOptional({ nullable: true })
  date_of_birth?: string | null;

  @ApiPropertyOptional({ nullable: true })
  address?: string | null;

  @ApiPropertyOptional({ nullable: true })
  marital_status?: string | null;

  @ApiPropertyOptional({ nullable: true })
  department?: string | null;

  @ApiPropertyOptional({ nullable: true })
  date_joined?: string | null;

  @ApiProperty({ format: 'uuid' })
  org_unit_id: string;

  @ApiPropertyOptional({ nullable: true })
  owner_unit_name?: string | null;

  @ApiProperty({ example: true })
  is_active: boolean;

  @ApiProperty({
    type: 'integer',
    example: 1,
    description:
      'Edit version (Phase 4.2); echo it back on update to detect conflicts',
  })
  version: number;

  @ApiProperty({ example: '2026-01-31T10:00:00.000Z' })
  created_at: string;
}

export class OrgUnitModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  parent_id?: string | null;

  @ApiProperty({
    enum: ['country', 'region', 'province', 'zone', 'area', 'parish'],
  })
  level: string;

  @ApiProperty({ example: 'Grace Parish' })
  name: string;

  @ApiPropertyOptional({ nullable: true })
  code?: string | null;

  @ApiProperty({ example: 'country_uuid.region_uuid.parish_uuid' })
  path: string;

  @ApiPropertyOptional({ nullable: true })
  address?: string | null;

  @ApiPropertyOptional({ type: Number, nullable: true })
  lat?: number | null;

  @ApiPropertyOptional({ type: Number, nullable: true })
  lng?: number | null;

  @ApiPropertyOptional({ nullable: true })
  leader_name?: string | null;

  @ApiPropertyOptional({ nullable: true })
  leader_phone?: string | null;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  leader_user_id?: string | null;

  @ApiProperty({ example: true })
  is_active: boolean;
}

export class UserModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'Ade Parish Pastor' })
  name: string;

  @ApiPropertyOptional({ nullable: true })
  phone?: string | null;

  @ApiPropertyOptional({ nullable: true })
  email?: string | null;

  @ApiProperty({ example: 'PARISH_PASTOR_ADMIN' })
  role: string;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  org_unit_id?: string | null;

  @ApiPropertyOptional({ nullable: true })
  language?: string | null;

  @ApiProperty({ example: true })
  is_active: boolean;

  @ApiPropertyOptional({ format: 'date-time', nullable: true })
  last_login_at?: string | null;

  @ApiProperty({ format: 'date-time' })
  created_at: string;
}

export class StageTotal {
  @ApiProperty({ example: 'New Convert' })
  stage: string;

  @ApiProperty({ type: 'integer', example: 4 })
  count: number;
}

export class UnitStatsModel {
  @ApiProperty({ format: 'uuid' })
  unitId: string;

  @ApiProperty({
    enum: ['country', 'region', 'province', 'zone', 'area', 'parish'],
  })
  level: string;

  @ApiProperty({ example: 'Grace Parish' })
  name: string;

  @ApiProperty({ example: 'country_uuid.parish_uuid' })
  path: string;

  @ApiProperty({
    type: 'integer',
    example: 3,
    description: 'Registered directly in this unit',
  })
  directConverts: number;

  @ApiProperty({
    type: 'integer',
    example: 16,
    description: 'This unit plus everything below it',
  })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 1 })
  directMembers: number;

  @ApiProperty({ type: 'integer', example: 7 })
  totalMembers: number;

  @ApiPropertyOptional({
    type: 'object',
    additionalProperties: { type: 'integer' },
  })
  byStage?: Record<string, number>;
}

export class CountrySummaryModel {
  @ApiProperty({ format: 'uuid' })
  countryId: string;

  @ApiProperty({ example: 'Nigeria' })
  name: string;

  @ApiProperty({ type: 'integer', example: 2 })
  regionCount: number;

  @ApiProperty({ type: 'integer', example: 4 })
  directConverts: number;

  @ApiProperty({ type: 'integer', example: 16 })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 2 })
  directMembers: number;

  @ApiProperty({ type: 'integer', example: 7 })
  totalMembers: number;
}

export class TokenPairModel {
  @ApiProperty({ example: 'eyJhbGciOi...' })
  accessToken: string;

  @ApiProperty({ example: 'v1.9f2c...' })
  refreshToken: string;

  @ApiProperty({ type: 'integer', example: 900 })
  expiresIn: number;
}

export class SessionUserModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'Ade Parish Pastor' })
  name: string;

  @ApiPropertyOptional({ nullable: true })
  phone?: string | null;

  @ApiPropertyOptional({ nullable: true })
  email?: string | null;

  @ApiProperty({ example: 'PARISH_PASTOR_ADMIN' })
  role: string;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  orgUnitId?: string | null;
}

export class AuthResultModel extends TokenPairModel {
  @ApiProperty({ type: SessionUserModel })
  user: SessionUserModel;

  @ApiProperty({
    example: false,
    description:
      'True while the account still holds an operator-issued password. The app ' +
      'must show the change-password screen and nothing else; the token itself is ' +
      'restricted to POST /auth/password/change regardless.',
  })
  mustChangePassword: boolean;
}

export class OkModel {
  @ApiProperty({ example: true })
  ok: boolean;
}

export class HealthModel {
  @ApiProperty({ example: 'ok' })
  status: string;

  @ApiProperty({ example: 'goye-api' })
  service: string;

  @ApiProperty({ example: '0.2.0' })
  version: string;

  @ApiProperty({ example: 'up' })
  database: string;

  @ApiProperty({ example: true, description: 'All migrations applied' })
  schema: boolean;

  @ApiProperty({ format: 'date-time' })
  timestamp: string;
}

export class OTPRequestedModel {
  @ApiProperty({ example: true })
  sent: boolean;

  @ApiProperty({
    type: 'integer',
    example: 300,
    description: 'Seconds until the code expires',
  })
  expiresInSeconds: number;
}

export class PromotionResultModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'Grace Adeyemi' })
  full_name: string;

  @ApiProperty({ format: 'uuid' })
  org_unit_id: string;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  promoted_from_convert_id?: string | null;
}

export class StageHistoryModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'New Convert' })
  from_stage: string;

  @ApiProperty({ example: "Believers' Class" })
  to_stage: string;

  @ApiPropertyOptional({ nullable: true })
  note?: string | null;

  @ApiProperty({ format: 'date-time' })
  changed_at: string;
}

export class PagedMeta {
  @ApiProperty({ type: 'integer', example: 1 })
  page: number;

  @ApiProperty({ type: 'integer', example: 25 })
  pageSize: number;

  @ApiProperty({
    type: 'integer',
    example: 42,
    description: 'Rows matching the filter, before paging',
  })
  total: number;
}

export class ConvertPageModel extends PagedMeta {
  @ApiProperty({ type: [ConvertModel] })
  data: ConvertModel[];
}

export class MemberPageModel extends PagedMeta {
  @ApiProperty({ type: [MemberModel] })
  data: MemberModel[];
}

export class RegionRollupModel {
  @ApiProperty({ format: 'uuid' })
  regionId: string;

  @ApiProperty({ example: 'Region A1' })
  name: string;

  @ApiProperty({ type: 'integer', example: 2 })
  provinceCount: number;

  @ApiProperty({ type: 'integer', example: 4 })
  directConverts: number;

  @ApiProperty({ type: 'integer', example: 16 })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 7 })
  totalMembers: number;
}

export class CountryTotalsModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'Country A' })
  name: string;

  @ApiProperty({ type: 'integer', example: 4 })
  directConverts: number;

  @ApiProperty({ type: 'integer', example: 16 })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 7 })
  totalMembers: number;
}

export class CountryDrilldownModel {
  @ApiProperty({ type: CountryTotalsModel })
  country: CountryTotalsModel;

  @ApiProperty({ type: [RegionRollupModel] })
  regions: RegionRollupModel[];

  @ApiProperty({ type: CountryTotalsModel })
  totals: CountryTotalsModel;
}

export class RegionChartModel {
  @ApiProperty({ format: 'uuid' })
  regionId: string;

  @ApiProperty({ example: 'Region A1' })
  name: string;

  @ApiProperty({ example: 'Country A' })
  countryName: string;

  @ApiProperty({ type: 'integer', example: 16 })
  totalConverts: number;
}

export class ChurchSummaryModel {
  @ApiProperty({ type: [CountrySummaryModel] })
  countries: CountrySummaryModel[];

  @ApiProperty({ type: [RegionChartModel] })
  regions: RegionChartModel[];

  @ApiProperty({ type: [StageTotal] })
  byStage: StageTotal[];

  @ApiProperty({ type: 'integer', example: 252 })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 252 })
  totalMembers: number;

  @ApiProperty({ type: 'integer', example: 126 })
  totalUnits: number;

  @ApiProperty({ type: 'integer', example: 255 })
  totalUsers: number;

  @ApiProperty({ type: 'integer', example: 12 })
  convertsThisWeek: number;
}

export class GlobalGrandTotalModel {
  @ApiProperty({ type: 'integer', example: 252 })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 252 })
  totalMembers: number;

  @ApiProperty({ type: 'integer', example: 126 })
  totalUnits: number;

  @ApiProperty({ type: 'integer', example: 255 })
  totalUsers: number;

  @ApiProperty({ type: 'integer', example: 12 })
  convertsThisWeek: number;
}

export class VerifyCacheModel {
  @ApiProperty({ type: UnitStatsModel })
  live: UnitStatsModel;

  @ApiPropertyOptional({
    type: 'object',
    additionalProperties: true,
    nullable: true,
    description: 'Cached unit_stats row, or null when it has not been written',
  })
  cached?: Record<string, unknown> | null;
}

export class ApiErrorModel {
  @ApiProperty({ type: 'integer', example: 403 })
  statusCode: number;

  @ApiProperty({ example: 'Outside your unit scope.' })
  message: string;

  @ApiPropertyOptional({ example: 'FORBIDDEN', nullable: true })
  code?: string | null;
}

/** The authenticated caller as decoded from the JWT (GET /users/me). */
export class CallerModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({
    enum: [
      'ADMIN',
      'COUNTRY_LEADER',
      'REGION_LEADER',
      'PROVINCE_LEADER',
      'ZONE_LEADER',
      'AREA_LEADER',
      'PARISH_PASTOR_ADMIN',
      'SOUL_WINNER',
      'FOLLOWUP_WORKER',
    ],
  })
  role: string;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  org_unit_id?: string | null;

  @ApiPropertyOptional({
    example: 'A1.12.3',
    nullable: true,
    description: 'ltree path of the caller unit',
  })
  org_unit_path?: string | null;

  @ApiPropertyOptional({ example: 'EN', nullable: true })
  language?: string | null;
}

export class StageCountModel {
  @ApiProperty({ example: 'New Convert' })
  stage: string;

  @ApiProperty({ type: 'integer', example: 12 })
  count: number;
}

export class DashboardModel {
  @ApiProperty({ format: 'uuid' })
  unitId: string;

  @ApiProperty({ example: 'parish' })
  level: string;

  @ApiProperty({ example: 'Grace Parish' })
  name: string;

  @ApiProperty({ example: 'a.b.c' })
  path: string;

  @ApiProperty({ type: 'integer', example: 3 })
  directConverts: number;

  @ApiProperty({ type: 'integer', example: 31 })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 2 })
  directMembers: number;

  @ApiProperty({ type: 'integer', example: 74 })
  totalMembers: number;

  @ApiProperty({ type: [StageCountModel] })
  byStage: StageCountModel[];

  @ApiProperty({ type: 'integer', example: 9 })
  contactedWithin24h: number;

  @ApiProperty({ type: 'integer', example: 80 })
  followupCompletionRate: number;

  @ApiProperty({ type: 'integer', example: 4 })
  neglectedConverts: number;

  @ApiProperty({ type: 'integer', example: 25 })
  baptisedPct: number;

  @ApiProperty({ type: 'integer', example: 10 })
  plantedPct: number;

  @ApiProperty({ type: 'integer', example: 7 })
  newThisWeek: number;

  @ApiProperty({ type: 'integer', example: 21 })
  newThisMonth: number;

  @ApiProperty({ type: 'integer', example: 12 })
  tractsShared: number;
}

/**
 * One row of the drill-down table.
 *
 * Same numbers as [UnitRollupModel] plus `isSelf`: the row standing for the unit
 * being drilled into (its own registrations), which the client shows apart from
 * its children and must not navigate into.
 */
export class UnitChildRowModel {
  @ApiProperty({ format: 'uuid' })
  unitId: string;

  @ApiProperty({ example: 'Grace Parish' })
  name: string;

  @ApiProperty({ example: 'parish' })
  level: string;

  @ApiProperty({ example: 'a.b.c' })
  path: string;

  @ApiProperty({
    example: false,
    description:
      'True on the single row that stands for the unit being drilled into. The client shows it separately and never navigates into it.',
  })
  isSelf: boolean;

  @ApiProperty({ type: 'integer', example: 3 })
  directConverts: number;

  @ApiProperty({ type: 'integer', example: 31 })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 2 })
  directMembers: number;

  @ApiProperty({ type: 'integer', example: 74 })
  totalMembers: number;
}

export class UnitRollupModel {
  @ApiProperty({ format: 'uuid' })
  unitId: string;

  @ApiProperty({ example: 'Grace Parish' })
  name: string;

  @ApiProperty({ example: 'parish' })
  level: string;

  @ApiProperty({ example: 'a.b.c' })
  path: string;

  @ApiProperty({ type: 'integer', example: 3 })
  directConverts: number;

  @ApiProperty({ type: 'integer', example: 31 })
  totalConverts: number;

  @ApiProperty({ type: 'integer', example: 2 })
  directMembers: number;

  @ApiProperty({ type: 'integer', example: 74 })
  totalMembers: number;
}

export class FollowupAssigneeModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'Grace Adeyemi' })
  name: string;

  @ApiProperty({ example: 'SOUL_WINNER' })
  role: string;

  @ApiProperty({ example: 'Grace Parish' })
  unit_name: string;
}

export class FollowupTaskModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ format: 'uuid' })
  convert_id: string;

  @ApiProperty({ example: 'Grace Adeyemi' })
  convert_name: string;

  @ApiPropertyOptional({ nullable: true })
  convert_phone?: string | null;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  assigned_user_id?: string | null;

  @ApiPropertyOptional({ nullable: true })
  assigned_user_name?: string | null;

  @ApiProperty({ enum: ['call', 'pray', 'visit', 'check_in'] })
  kind: string;

  @ApiProperty({ format: 'date-time' })
  due_at: string;

  @ApiProperty({ enum: ['pending', 'done', 'skipped'] })
  status: string;

  @ApiPropertyOptional({ nullable: true })
  outcome?: string | null;

  @ApiPropertyOptional({ format: 'date-time', nullable: true })
  completed_at?: string | null;

  @ApiProperty({ type: 'integer', example: 0 })
  escalation_level: number;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  escalated_to_user_id?: string | null;

  @ApiPropertyOptional({ format: 'uuid', nullable: true })
  org_unit_id?: string | null;

  @ApiProperty({ example: true })
  overdue: boolean;
}

export class FollowupSummaryModel {
  @ApiProperty({ type: 'integer', example: 6 })
  dueToday: number;

  @ApiProperty({ type: 'integer', example: 2 })
  overdue: number;

  @ApiProperty({ type: 'integer', example: 11 })
  doneThisWeek: number;

  @ApiProperty({ type: 'integer', example: 72 })
  completionRate: number;
}

export class TractModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ example: 'Who is Jesus? — Yoruba' })
  title: string;

  @ApiProperty({ example: 'Yoruba' })
  language: string;

  @ApiProperty({ enum: ['text', 'slides', 'video'] })
  kind: string;

  @ApiPropertyOptional({ nullable: true })
  body?: string | null;

  @ApiPropertyOptional({ nullable: true })
  media_url?: string | null;

  @ApiPropertyOptional({ nullable: true })
  thumbnail_url?: string | null;

  @ApiProperty({ example: true })
  is_published: boolean;

  @ApiProperty({ format: 'date-time' })
  created_at: string;

  @ApiProperty({ format: 'date-time' })
  updated_at: string;
}

export class TractShareModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ format: 'uuid' })
  tract_id: string;

  @ApiProperty({ example: 'Who is Jesus?' })
  tract_title: string;

  @ApiProperty({ enum: ['whatsapp', 'sms', 'link'] })
  channel: string;

  @ApiProperty({ example: 'https://goye.app/t/AbC123' })
  trackable_link: string;

  @ApiProperty({ example: 'AbC123' })
  share_token: string;

  @ApiProperty({ type: 'integer', example: 3 })
  opens: number;

  @ApiProperty({ format: 'uuid' })
  org_unit_id: string;

  @ApiProperty({ format: 'date-time' })
  created_at: string;

  @ApiPropertyOptional({
    nullable: true,
    example: 'https://wa.me/2348012345678?text=Who%20is%20Jesus%3F…',
    description:
      'Deep link that opens WhatsApp/SMS with the message pre-filled (Phase 4.1)',
  })
  share_link?: string | null;

  @ApiProperty({
    example: 'Who is Jesus? — https://goye.app/t/AbC123',
    description:
      'The pre-filled message, for clients that cannot open a deep link',
  })
  share_text: string;
}

export class TractChannelStatModel {
  @ApiProperty({ example: 'whatsapp' })
  channel: string;

  @ApiProperty({ type: 'integer', example: 12 })
  shares: number;

  @ApiProperty({ type: 'integer', example: 30 })
  opens: number;
}

export class TractStatModel {
  @ApiProperty({ format: 'uuid' })
  tractId: string;

  @ApiProperty({ example: 'Who is Jesus?' })
  title: string;

  @ApiProperty({ type: 'integer', example: 4 })
  shares: number;

  @ApiProperty({ type: 'integer', example: 9 })
  opens: number;
}

export class TractAnalyticsModel {
  @ApiProperty({ type: 'integer', example: 12 })
  shares: number;

  @ApiProperty({ type: 'integer', example: 30 })
  opens: number;

  @ApiProperty({
    type: 'integer',
    example: 250,
    description: 'Opens per 100 shares',
  })
  openRate: number;

  @ApiProperty({ type: [TractChannelStatModel] })
  byChannel: TractChannelStatModel[];

  @ApiProperty({ type: [TractStatModel] })
  byTract: TractStatModel[];
}

/** One outbound channel and what it has used this month (Phase 4.1). */
export class ChannelStatusModel {
  @ApiProperty({ enum: ['sms', 'whatsapp', 'push', 'email'] })
  kind: string;

  @ApiProperty({ example: 'termii' })
  provider: string;

  @ApiProperty({ example: true })
  configured: boolean;

  @ApiProperty({ example: 2000 })
  monthlyCap: number;

  @ApiProperty({ example: 137 })
  sentThisMonth: number;

  @ApiProperty({ example: 1863, nullable: true })
  remaining: number | null;

  @ApiProperty({ example: true })
  allowsMessages: boolean;
}

export class MessageUsageRowModel {
  @ApiProperty({ example: 'sms' })
  channel: string;

  @ApiProperty({ example: 'otp' })
  kind: string;

  @ApiProperty({ example: '2026-12' })
  month: string;

  @ApiProperty({ example: 137 })
  used: number;

  @ApiProperty({ example: 2 })
  rejected: number;
}

export class MessageTotalsModel {
  @ApiProperty({ example: 140 })
  used: number;

  @ApiProperty({ example: 27_500 })
  cap: number;

  @ApiProperty({ example: 2 })
  rejected: number;
}

export class MessageUsageReportModel {
  @ApiProperty({ example: '2026-12' })
  month: string;

  @ApiProperty()
  generatedAt: string;

  @ApiProperty({ type: [ChannelStatusModel] })
  channels: ChannelStatusModel[];

  @ApiProperty({ type: [MessageUsageRowModel] })
  byKind: MessageUsageRowModel[];

  @ApiProperty({ type: MessageTotalsModel })
  totals: MessageTotalsModel;
}

/** One field that differed when an offline edit overwrote a newer row (4.2). */
export class FieldConflictModel {
  @ApiProperty({ description: 'What the device sent', nullable: true })
  device: unknown;

  @ApiProperty({ description: 'What the server had', nullable: true })
  server: unknown;
}

export class SyncConflictModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ enum: ['converts', 'members'] })
  entity: string;

  @ApiProperty({ format: 'uuid' })
  entity_id: string;

  @ApiProperty({ type: 'integer', nullable: true, example: 2 })
  client_version: number | null;

  @ApiProperty({ type: 'integer', example: 4 })
  server_version: number;

  @ApiProperty({
    type: 'object',
    additionalProperties: { $ref: '#/components/schemas/FieldConflictModel' },
    description: 'Differing fields, keyed by column name',
  })
  fields: Record<string, FieldConflictModel>;

  @ApiProperty({ format: 'uuid', nullable: true })
  actor_user_id: string | null;

  @ApiProperty({ format: 'date-time' })
  created_at: string;
}

/** What the device needs to describe its own sync state honestly (4.2). */
export class SyncStatusModel {
  @ApiProperty({
    example: true,
    description: 'True when the API can be reached',
  })
  reachable: boolean;

  @ApiProperty({ format: 'date-time' })
  serverTime: string;

  @ApiProperty({
    type: 'integer',
    example: 3,
    description:
      "Conflicts recorded in the caller's subtree in the last 30 days",
  })
  openConflicts: number;

  @ApiProperty({
    type: 'integer',
    example: 25,
    description: 'Largest page the API will serve',
  })
  maxBatch: number;

  @ApiProperty({
    example: 'v1',
    description: 'Contract version the client should match',
  })
  contractVersion: string;
}

/** One row of a batch sync result (Phase 4.2). */
export class BatchItemResultModel {
  @ApiProperty({
    type: 'integer',
    example: 0,
    description: 'Position in the request',
  })
  index: number;

  @ApiProperty({ format: 'uuid', nullable: true })
  clientUuid: string | null;

  @ApiProperty({ example: true })
  ok: boolean;

  @ApiPropertyOptional({ format: 'uuid' })
  id?: string;

  @ApiPropertyOptional({ format: 'uuid' })
  ownerOrgUnitId?: string;

  @ApiPropertyOptional({ example: 'This unit is outside your scope.' })
  error?: string;
}

export class SyncBatchResultModel {
  @ApiProperty({ type: 'integer', example: 12 })
  received: number;

  @ApiProperty({ type: 'integer', example: 11 })
  stored: number;

  @ApiProperty({ type: 'integer', example: 1 })
  failed: number;

  @ApiProperty({ type: [BatchItemResultModel] })
  results: BatchItemResultModel[];
}

// ------------------------------------------------------------------ privacy 4.3

export class ConsentTextModel {
  @ApiProperty({ example: '2026-12-v1' })
  version: string;

  @ApiProperty({
    description:
      'The exact wording the person agreed to; stored with every event',
  })
  text: string;
}

export class ConsentEventModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ enum: ['granted', 'withdrawn', 'reaffirmed'] })
  action: string;

  @ApiProperty({ example: '2026-12-v1' })
  text_version: string;

  @ApiProperty({ format: 'uuid', nullable: true })
  actor_user_id: string | null;

  @ApiProperty({ format: 'date-time' })
  created_at: string;

  @ApiPropertyOptional({ nullable: true })
  note?: string | null;
}

export class ConsentModel {
  @ApiProperty({ enum: ['converts', 'members'] })
  entity: string;

  @ApiProperty({ format: 'uuid' })
  entityId: string;

  @ApiProperty({ example: true })
  granted: boolean;

  @ApiProperty({ format: 'date-time', nullable: true })
  timestamp: string | null;

  @ApiProperty({ example: '2026-12-v1' })
  textVersion: string;

  @ApiProperty()
  text: string;

  @ApiProperty({ type: [ConsentEventModel] })
  history: ConsentEventModel[];
}

export class PersonExportModel {
  @ApiProperty({ enum: ['converts', 'members'] })
  entity: string;

  @ApiProperty({ format: 'date-time' })
  exportedAt: string;

  @ApiProperty({ example: '2026-12-v1' })
  textVersion: string;

  @ApiProperty({ type: 'object', additionalProperties: true })
  person: Record<string, unknown>;

  @ApiProperty({ type: [ConsentEventModel] })
  consent: ConsentEventModel[];

  @ApiProperty({ type: 'array', items: { type: 'object' } })
  stageHistory: unknown[];

  @ApiProperty({ type: 'array', items: { type: 'object' } })
  followupTasks: unknown[];

  @ApiProperty({ type: 'array', items: { type: 'object' } })
  followupLogs: unknown[];

  @ApiProperty({ nullable: true, type: 'object', additionalProperties: true })
  memberRecord: unknown | null;

  @ApiProperty({ type: 'array', items: { type: 'object' } })
  erasureRequests: unknown[];
}

export class ErasureResultModel {
  @ApiProperty({ example: true })
  ok: boolean;

  @ApiProperty({ format: 'uuid' })
  requestId: string;

  @ApiProperty({ enum: ['anonymised', 'deleted'], example: 'anonymised' })
  method: string;

  @ApiProperty({ type: [String], example: ['full_name', 'phone', 'address'] })
  clearedFields: string[];
}

export class RetentionPolicyModel {
  @ApiProperty({ example: 'converts' })
  table_name: string;

  @ApiProperty({ example: 2555 })
  retain_days: number;

  @ApiProperty({ example: true })
  only_inactive: boolean;

  @ApiProperty()
  rationale: string;

  @ApiProperty({ format: 'date-time' })
  updated_at: string;
}

export class RetentionCandidateModel {
  @ApiProperty({ example: 'otp_codes' })
  table: string;

  @ApiProperty({ example: 1 })
  retainDays: number;

  @ApiProperty({ example: 0 })
  candidates: number;
}

/** Phase 4.4 — one server-side security setting, as Admin sees it. */
export class SecuritySettingModel {
  @ApiProperty({ example: 'lockout_threshold' })
  key: string;

  @ApiProperty({ example: '5' })
  value: string;

  @ApiProperty({ format: 'date-time' })
  updatedAt: string;
}

export class SecurityProblemModel {
  @ApiProperty({ example: 'JWT_SECRET' })
  key: string;

  @ApiProperty({ example: 'is not set' })
  problem: string;

  @ApiProperty({ example: true })
  fatalInProduction: boolean;
}

export class SecuritySettingsModel {
  @ApiProperty({ type: [SecuritySettingModel] })
  settings: SecuritySettingModel[];

  @ApiProperty({
    description:
      'Configuration problems found at boot (fatal ones stop production).',
    type: [SecurityProblemModel],
  })
  problems: SecurityProblemModel[];
}

/** The outcome of an Admin unlocking an account. */
export class UnlockResultModel {
  @ApiProperty({ format: 'uuid' })
  userId: string;

  @ApiProperty({ example: true })
  ok: boolean;

  @ApiProperty({
    description: 'Failed logins that were cleared by the unlock.',
    example: 5,
  })
  clearedFailures: number;
}

export class UpdateCheckModel {
  @ApiProperty({ example: 'windows', enum: ['android', 'ios', 'windows'] })
  platform: string;

  @ApiProperty({ example: '0.5.0' })
  latestVersion: string;

  @ApiProperty({ example: 5 })
  latestBuild: number;

  @ApiProperty({
    example: '0.4.0',
    description: 'Below this the client must update before it can be used.',
  })
  minimumVersion: string;

  @ApiProperty({ example: true })
  updateAvailable: boolean;

  @ApiProperty({
    example: false,
    description: 'A hard gate: the app must refuse to continue.',
  })
  updateRequired: boolean;

  @ApiProperty({
    example: 'https://downloads.goye.ng/GoYe-Setup-0.5.0.exe',
  })
  url: string;

  @ApiProperty({ example: 'Pilot release for the desktop office.' })
  notes: string;

  @ApiProperty({ format: 'date-time' })
  publishedAt: string;

  @ApiProperty({
    example: 48234496,
    nullable: true,
    required: false,
    description:
      'Installer size, when the operator published it. Null rather than 0: a ' +
      'zero size would be a lie a client could act on.',
  })
  sizeBytes?: number | null;

  @ApiProperty({
    example: null,
    nullable: true,
    required: false,
    description:
      'SHA-256 of the installer. The desktop updater verifies this before ' +
      'running the download; null means no hash was published, and the updater ' +
      'refuses rather than running an unverified file.',
  })
  sha256?: string | null;

  @ApiProperty({ example: '0.4.0', description: 'What the caller reported.' })
  checkedVersion: string;

  @ApiProperty({ example: null, nullable: true, required: false })
  checkedBuild?: number | null;
}

/** Phase 8.1 — a reporting period: a quarter, a year, or an explicit window. */
export class KpiPeriodModel {
  @ApiProperty({
    example: '2026-01-01',
    description: 'Inclusive start, ISO date.',
  })
  from: string;

  @ApiProperty({
    example: '2026-03-31',
    description: 'Inclusive end, ISO date.',
  })
  to: string;

  @ApiProperty({
    example: '2026 Q1',
    description: 'How the period is written.',
  })
  label: string;
}

/** Every figure the report states, for one scope. */
export class KpiTotalsModel {
  @ApiProperty({ example: 84, description: 'Tracts shared in the period.' })
  tractsShared: number;

  @ApiProperty({ example: 31, description: 'Opens of those shares.' })
  tractsOpened: number;

  @ApiProperty({ example: 52, description: 'Converts decided in the period.' })
  decisions: number;

  @ApiProperty({
    example: 68,
    description: 'Share contacted within 24h — see KPI_DEFINITIONS.md.',
  })
  contactedWithin24hPct: number;

  @ApiProperty({
    example: 71,
    description: 'Follow-ups due in the period, done.',
  })
  followupCompletionPct: number;

  @ApiProperty({
    example: 22,
    description: 'Baptised within 6 months of deciding.',
  })
  baptisedWithin6MonthsPct: number;

  @ApiProperty({
    example: 9,
    description: 'Planted within 6 months of deciding.',
  })
  plantedWithin6MonthsPct: number;

  @ApiProperty({
    example: 4,
    description: 'Active, uncontacted for over a week.',
  })
  neglectedConverts: number;

  @ApiProperty({
    example: 12,
    description: 'Users who shared or completed work.',
  })
  activeSoulWinners: number;

  @ApiProperty({
    example: 7,
    description: 'Parishes that registered somebody.',
  })
  parishesOnboarded: number;

  @ApiProperty({
    example: 64,
    description: 'Active parishes, the denominator.',
  })
  parishesTotal: number;

  @ApiProperty({ example: 252, description: 'Rolled up from unit_stats.' })
  totalConverts: number;

  @ApiProperty({ example: 252, description: 'Rolled up from unit_stats.' })
  totalMembers: number;
}

/** A target, and whether it was met. `null` where the brief sets none. */
export class KpiTargetModel {
  @ApiProperty({
    example: 60,
    nullable: true,
    description: 'The target, or null when the brief sets none.',
  })
  target: number | null;

  @ApiProperty({
    example: true,
    nullable: true,
    description: 'Whether it was met, or null with no target.',
  })
  met: boolean | null;

  @ApiProperty({
    example: 'Master spec, Module C: 60% or more of follow-ups due are done.',
    description: 'Why this target, or what the figure means without one.',
  })
  basis: string;
}

/**
 * The target verdicts, one per judged figure.
 *
 * These four are the figures the report judges (three with no target, stated as
 * such rather than omitted). The service builds them from a single `TARGETS`
 * table; this class is the documented shape, not the source of truth.
 */
export class KpiTargetsModel {
  @ApiProperty({ type: KpiTargetModel })
  followupCompletionPct: KpiTargetModel;

  @ApiProperty({ type: KpiTargetModel })
  contactedWithin24hPct: KpiTargetModel;

  @ApiProperty({ type: KpiTargetModel })
  baptisedWithin6MonthsPct: KpiTargetModel;

  @ApiProperty({ type: KpiTargetModel })
  plantedWithin6MonthsPct: KpiTargetModel;
}

/** One region's figures, under its country. */
export class RegionKpiModel extends KpiTotalsModel {
  @ApiProperty({ example: '…' })
  regionId: string;

  @ApiProperty({ example: 'Lagos Region' })
  regionName: string;

  @ApiProperty({ example: 2, description: 'Provinces beneath the region.' })
  provinces: number;
}

/** One country's figures, with its regions nested. */
export class CountryKpiModel extends KpiTotalsModel {
  @ApiProperty({ example: '…' })
  countryId: string;

  @ApiProperty({ example: 'Nigeria' })
  countryName: string;

  @ApiProperty({ type: [RegionKpiModel] })
  regions: RegionKpiModel[];
}

/** The whole report: totals, the roll-up, and the target verdicts. */
export class KpiReportModel {
  @ApiProperty({ type: KpiPeriodModel })
  period: KpiPeriodModel;

  @ApiProperty({
    example: 'global',
    enum: ['global', 'country', 'unit'],
    description:
      'global/country for Admin; unit means the caller’s own org unit and everything below it.',
  })
  scope: 'global' | 'country' | 'unit';

  @ApiProperty({ example: null, nullable: true })
  countryId: string | null;

  @ApiProperty({ example: null, nullable: true })
  countryName: string | null;

  @ApiPropertyOptional({
    format: 'uuid',
    nullable: true,
    description:
      'The caller’s own unit for a unit-scoped report; null for Admin scopes.',
  })
  unitId?: string | null;

  @ApiPropertyOptional({
    example: 'Lagos Region',
    nullable: true,
    description: 'Name of the caller’s own unit on a unit-scoped report.',
  })
  unitName?: string | null;

  @ApiPropertyOptional({
    example: 'region',
    nullable: true,
    description: 'Level of the caller’s own unit on a unit-scoped report.',
  })
  unitLevel?: string | null;

  @ApiProperty({ type: KpiTotalsModel })
  totals: KpiTotalsModel;

  @ApiProperty({ type: [CountryKpiModel] })
  countries: CountryKpiModel[];

  @ApiProperty({ type: KpiTargetsModel })
  targets: KpiTargetsModel;

  @ApiProperty({ example: '2026-12-09T10:00:00.000Z' })
  generatedAt: string;
}

export class DatabaseHealthModel {
  @ApiProperty({ example: true })
  reachable: boolean;

  @ApiProperty({
    example: 3.4,
    nullable: true,
    description: 'Round-trip of SELECT 1, in milliseconds.',
  })
  latencyMs: number | null;

  @ApiProperty({ example: true, description: 'Schema migrated to this build.' })
  schemaReady: boolean;

  @ApiProperty({
    nullable: true,
    description: "The largest table, by the planner's own estimate.",
    example: { table: 'followup_logs', rows: 41230 },
  })
  largest: { table: string; rows: number } | null;

  @ApiProperty({
    example: 12,
    nullable: true,
    description: 'Oldest open transaction, in seconds. Long ones stall vacuum.',
  })
  oldestTransactionAgeSeconds: number | null;

  @ApiProperty({ enum: ['ok', 'warn', 'critical'] })
  status: 'ok' | 'warn' | 'critical';
}

export class QueueHealthModel {
  @ApiProperty({ example: 240, description: 'Syncs accepted in the window.' })
  accepted: number;

  @ApiProperty({ example: 3, description: 'Conflicts recorded in the window.' })
  conflicts: number;

  @ApiProperty({
    example: 1.3,
    description: 'Conflicts as a share of accepted syncs.',
  })
  conflictPct: number;

  @ApiProperty({ example: 42, nullable: true })
  oldestConflictMinutes: number | null;

  @ApiProperty({ example: 24 })
  windowHours: number;

  @ApiProperty({ enum: ['ok', 'warn', 'critical'] })
  status: 'ok' | 'warn' | 'critical';
}

export class ChannelSpendModel {
  @ApiProperty({ enum: ['sms', 'whatsapp', 'push', 'email'] })
  channel: 'sms' | 'whatsapp' | 'push' | 'email';

  @ApiProperty({ example: 410 })
  used: number;

  @ApiProperty({ example: 2000 })
  cap: number;

  @ApiProperty({ example: 20.5 })
  usedPct: number;

  @ApiProperty({
    example: 0,
    description: 'Messages the cap refused — demand the budget could not meet.',
  })
  rejected: number;

  @ApiProperty({
    example: null,
    nullable: true,
    description: 'Day of the month the cap runs out at this pace, if it does.',
  })
  projectedExhaustionDay: number | null;

  @ApiProperty({ enum: ['ok', 'warn', 'critical'] })
  status: 'ok' | 'warn' | 'critical';
}

export class CostMonitorModel {
  @ApiProperty({ example: '2026-12' })
  month: string;

  @ApiProperty({ type: [ChannelSpendModel] })
  channels: ChannelSpendModel[];

  @ApiProperty({ enum: ['ok', 'warn', 'critical'] })
  status: 'ok' | 'warn' | 'critical';
}

/** The whole operational picture, with one status to alert on. */
export class OperationsReportModel {
  @ApiProperty({ example: '2026-12-09T10:00:00.000Z' })
  generatedAt: string;

  @ApiProperty({ type: DatabaseHealthModel })
  database: DatabaseHealthModel;

  @ApiProperty({ type: QueueHealthModel })
  queue: QueueHealthModel;

  @ApiProperty({ type: CostMonitorModel })
  cost: CostMonitorModel;

  @ApiProperty({ enum: ['ok', 'warn', 'critical'] })
  status: 'ok' | 'warn' | 'critical';
}

// ---------------------------------------------------------------- feedback

/**
 * One message a user sent from inside the app.
 *
 * Fields are the database's snake_case columns, like the other raw-row models:
 * the generated Dart client reads both spellings (A-22), so this does not have
 * to be translated into camelCase and back.
 */
export class FeedbackModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ format: 'uuid', nullable: true, type: String })
  user_id: string | null;

  @ApiProperty({ example: 'Ada Obi' })
  user_name: string;

  @ApiProperty({ example: 'SOUL_WINNER' })
  user_role: string;

  @ApiProperty({ format: 'uuid', nullable: true, type: String })
  org_unit_id: string | null;

  @ApiProperty({ enum: ['bug', 'question', 'praise', 'complaint', 'other'] })
  category: 'bug' | 'question' | 'praise' | 'complaint' | 'other';

  @ApiProperty({ example: 'The follow-up list shows a blank name.' })
  body: string;

  @ApiProperty({ nullable: true, type: String, example: '/followup' })
  screen: string | null;

  @ApiProperty({ nullable: true, type: String, example: '0.8.0' })
  app_version: string | null;

  @ApiProperty({ enum: ['new', 'in_progress', 'answered', 'closed'] })
  status: 'new' | 'in_progress' | 'answered' | 'closed';

  @ApiProperty({ nullable: true, type: String })
  admin_note: string | null;

  @ApiProperty({ format: 'uuid', nullable: true, type: String })
  handled_by: string | null;

  @ApiProperty({ nullable: true, type: String, format: 'date-time' })
  handled_at: string | null;

  @ApiProperty({ format: 'date-time' })
  created_at: string;

  @ApiProperty({ format: 'date-time' })
  updated_at: string;
}

/**
 * How many messages sit in each state.
 *
 * Spelled out per state rather than as a map, because the generated client turns
 * a map into `Map<String, dynamic>` and every reader then casts. `new` is named
 * `newCount` deliberately: a field literally called `new` is a Dart reserved word,
 * and the generator would have escaped it to `new_`, which is worse to read than
 * a clearer name.
 */
export class FeedbackCountsModel {
  @ApiProperty({ example: 3 })
  newCount: number;

  @ApiProperty({ example: 1 })
  inProgress: number;

  @ApiProperty({ example: 12 })
  answered: number;

  @ApiProperty({ example: 4 })
  closed: number;
}

/** A page of the Admin inbox, with the counts for the header. */
export class FeedbackInboxModel {
  @ApiProperty({ type: [FeedbackModel] })
  items: FeedbackModel[];

  @ApiProperty({ example: 20 })
  total: number;

  @ApiProperty({ type: FeedbackCountsModel })
  counts: FeedbackCountsModel;
}

/**
 * One idea in the feature-request log.
 *
 * `votes` is the count the log sorts on; `voted` is whether *you* voted, so the
 * screen does not need a second request per row.
 */
export class FeatureRequestModel {
  @ApiProperty({ format: 'uuid' })
  id: string;

  @ApiProperty({ format: 'uuid', nullable: true, type: String })
  user_id: string | null;

  @ApiProperty({ example: 'Ada Obi' })
  user_name: string;

  @ApiProperty({ example: 'SOUL_WINNER' })
  user_role: string;

  @ApiProperty({ example: 'Offline mode for the soul-winner form' })
  title: string;

  @ApiProperty({ example: 'Our area has no network on Sundays.' })
  detail: string;

  @ApiProperty({ enum: ['proposed', 'planned', 'declined', 'shipped'] })
  status: 'proposed' | 'planned' | 'declined' | 'shipped';

  @ApiProperty({ nullable: true, type: String, example: '0.9.0' })
  shipped_in: string | null;

  @ApiProperty({ nullable: true, type: String })
  admin_note: string | null;

  @ApiProperty({ example: 7 })
  votes: number;

  @ApiProperty({ example: true })
  voted: boolean;

  @ApiProperty({ format: 'date-time' })
  created_at: string;

  @ApiProperty({ format: 'date-time' })
  updated_at: string;
}

/** What `POST /privacy/:entity/:id/consent` returns. */
export class ConsentResultModel {
  @ApiProperty({ example: true })
  ok: true;

  @ApiProperty({ enum: ['granted', 'withdrawn', 'reaffirmed'] })
  action: string;

  @ApiProperty({
    example: '2026-01-v1',
    description: 'Which consent text the person agreed to; the log needs it.',
  })
  textVersion: string;
}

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

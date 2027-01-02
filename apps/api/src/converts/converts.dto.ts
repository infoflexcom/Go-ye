import { ApiProperty, ApiPropertyOptional, PartialType } from '@nestjs/swagger';
import {
  ArrayMaxSize,
  IsArray,
  IsBoolean,
  IsDateString,
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  Min,
  MinLength,
  ValidateIf,
} from 'class-validator';

export const CONVERT_STAGES = [
  'New Convert',
  "Believers' Class",
  'Baptismal Class',
  'Baptised',
  'Planted in Parish',
] as const;

/** Matches the `convert_status` enum in `001_init.sql`. */
export const CONVERT_STATUSES = ['active', 'inactive', 'removed'] as const;

/** The default visibility for a list: everything a worker works with. */
export const DEFAULT_VISIBLE_STATUSES = ['active', 'inactive'];

export const LANGUAGES = [
  'EN',
  'Yoruba',
  'Hausa',
  'Igbo',
  'French',
  'Pidgin',
] as const;

export class CreateConvertDto {
  @ApiProperty({ example: 'Chinedu Okafor' })
  @IsString()
  @MinLength(2)
  @MaxLength(160)
  fullName: string;

  @ApiPropertyOptional({ example: '+2348012345678' })
  @IsOptional()
  @IsString()
  @MaxLength(32)
  phone?: string;

  @ApiPropertyOptional({ enum: ['male', 'female'] })
  @IsOptional()
  @IsString()
  gender?: string;

  @ApiPropertyOptional({ example: '25-34' })
  @IsOptional()
  @IsString()
  ageRange?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  address?: string;

  @ApiPropertyOptional({ example: '2026-12-01' })
  @IsOptional()
  @IsDateString()
  decisionDate?: string;

  @ApiPropertyOptional({ enum: LANGUAGES, default: 'EN' })
  @IsOptional()
  @IsIn(LANGUAGES as unknown as string[])
  language?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  notes?: string;

  /**
   * Consent is mandatory: the database rejects a convert without it. Expressed
   * as "must be literally true" rather than @IsBoolean so a client sending
   * false gets a validation error, not a 500 from the DB check.
   */
  @ApiProperty({
    type: Boolean,
    example: true,
    description:
      'Consent must be explicitly given before storing the person (must be true).',
  })
  @IsBoolean()
  @IsIn([true], { message: 'consentGiven must be true — consent is mandatory' })
  consentGiven: boolean;

  @ApiProperty({
    description:
      'Unit that owns this convert. Must be your own unit (or any unit, for Admin).',
    format: 'uuid',
  })
  @IsUUID()
  ownerOrgUnitId: string;

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  assignedParishId?: string;

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  assignedFollowupUserId?: string;

  @ApiPropertyOptional({
    description: 'Offline-generated id for idempotent sync',
    format: 'uuid',
  })
  @IsOptional()
  @IsUUID()
  clientUuid?: string;
}

export class UpdateConvertDto extends PartialType(CreateConvertDto) {
  @ApiPropertyOptional({ enum: CONVERT_STAGES })
  @IsOptional()
  @IsIn(CONVERT_STAGES as unknown as string[])
  stage?: string;

  @ApiPropertyOptional({ enum: ['active', 'inactive', 'removed'] })
  @IsOptional()
  @IsIn(['active', 'inactive', 'removed'])
  status?: string;

  @ApiPropertyOptional({
    type: 'integer',
    minimum: 1,
    description:
      'Version the edit is based on (Phase 4.2). When the server is ahead the ' +
      'edit still wins, and the overwritten values are recorded as a conflict.',
  })
  @IsOptional()
  @IsInt()
  @Min(1)
  version?: number;

  @ApiPropertyOptional({
    format: 'uuid',
    description:
      'Idempotency key of the queued offline write, for the conflict record',
  })
  @IsOptional()
  @IsUUID()
  clientUuid?: string;
}

/**
 * A batch row is validated by the SERVICE, not by the pipe — deliberately.
 *
 * With `@ValidateNested` one malformed record (a phone with letters, a missing
 * consent) rejected the entire batch with a 400, which is the worst possible
 * answer for a device holding a week of records: the good rows never land and the
 * bad one is retried forever. The service stores what is valid and reports each
 * bad row by index, and the client drops exactly those from its queue.
 */
export class BatchConvertsDto {
  @ApiProperty({
    type: 'array',
    items: { type: 'object' },
    description:
      'Up to 200 offline records. Each is validated and stored independently.',
  })
  @IsArray()
  @ArrayMaxSize(200)
  records: CreateConvertDto[];
}

export class ListConvertsQuery {
  @ApiPropertyOptional({
    description: 'Limit to one unit (must be inside your subtree)',
  })
  @IsOptional()
  @IsUUID()
  unitId?: string;

  @ApiPropertyOptional({ enum: CONVERT_STAGES })
  @IsOptional()
  @IsIn(CONVERT_STAGES as unknown as string[])
  stage?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  search?: string;

  /**
   * Which `status` values to include. Omitted means **everything except
   * `'removed'`** — see the note in `converts.service.ts`. `inactive` stays visible
   * because a withdrawn consent record is something a pastor must be able to see and
   * act on; a `removed` record is not.
   */
  @ApiPropertyOptional({
    enum: CONVERT_STATUSES,
    isArray: true,
    description:
      "Defaults to every status except 'removed'. Pass 'removed' explicitly to " +
      'audit an erasure, or ' +
      'list inactive (consent-withdrawn) records only.',
  })
  @IsOptional()
  @IsIn(CONVERT_STATUSES as unknown as string[], { each: true })
  status?: string | string[];

  @ApiPropertyOptional({ type: 'integer', default: 1, minimum: 1 })
  @IsOptional()
  page?: number;

  @ApiPropertyOptional({
    type: 'integer',
    default: 25,
    minimum: 1,
    maximum: 200,
  })
  @IsOptional()
  pageSize?: number;
}

export class PromoteConvertDto {
  @ApiPropertyOptional({
    description: 'Member record details. Defaults are copied from the convert.',
  })
  @IsOptional()
  @IsString()
  department?: string;

  @ApiPropertyOptional({ enum: ['single', 'married', 'widowed', 'divorced'] })
  @IsOptional()
  @ValidateIf((o) => o.maritalStatus !== undefined)
  @IsString()
  maritalStatus?: string;
}

export class AssignFollowupDto {
  @ApiProperty({
    format: 'uuid',
    description: 'The person who will follow this decision up',
  })
  @IsUUID()
  userId: string;
}

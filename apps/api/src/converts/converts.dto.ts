import { ApiProperty, ApiPropertyOptional, PartialType } from '@nestjs/swagger';
import {
  IsBoolean,
  IsDateString,
  IsIn,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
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

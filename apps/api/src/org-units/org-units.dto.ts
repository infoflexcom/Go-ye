import { ApiProperty, ApiPropertyOptional, PartialType } from '@nestjs/swagger';
import {
  IsBoolean,
  IsIn,
  IsLatitude,
  IsLongitude,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  MinLength,
} from 'class-validator';

export const ORG_LEVELS = [
  'country',
  'region',
  'province',
  'zone',
  'area',
  'parish',
] as const;
export type OrgLevel = (typeof ORG_LEVELS)[number];

export class CreateOrgUnitDto {
  @ApiProperty({ enum: ORG_LEVELS })
  @IsIn(ORG_LEVELS as unknown as string[])
  level: OrgLevel;

  @ApiProperty({ example: 'Lagos Province' })
  @IsString()
  @MinLength(2)
  @MaxLength(120)
  name: string;

  @ApiPropertyOptional({
    description: 'Optional human-readable code, e.g. NG-LA',
  })
  @IsOptional()
  @IsString()
  @MaxLength(40)
  code?: string;

  @ApiPropertyOptional({
    description: 'Parent unit. Required for everything except a country.',
    format: 'uuid',
  })
  @IsOptional()
  @IsUUID()
  parentId?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  address?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsLatitude()
  lat?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsLongitude()
  lng?: number;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  leaderName?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  leaderPhone?: string;

  @ApiPropertyOptional({
    format: 'uuid',
    description:
      'The user who leads this unit. Lets the creator hand the new unit to its leader in one step (3.1).',
  })
  @IsOptional()
  @IsUUID()
  leaderUserId?: string;
}

export class UpdateOrgUnitDto extends PartialType(CreateOrgUnitDto) {
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  isActive?: boolean;
}

export class MoveOrgUnitDto {
  @ApiProperty({
    description: 'The new parent. Must be exactly one level above this unit.',
    format: 'uuid',
    nullable: true,
  })
  @IsOptional()
  @IsUUID()
  parentId: string | null;
}

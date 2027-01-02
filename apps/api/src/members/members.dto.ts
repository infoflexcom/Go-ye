import { ApiProperty, ApiPropertyOptional, PartialType } from '@nestjs/swagger';
import {
  IsBoolean,
  IsInt,
  Min,
  IsDateString,
  IsEmail,
  IsOptional,
  IsString,
  IsUUID,
  MaxLength,
  MinLength,
} from 'class-validator';

export class CreateMemberDto {
  @ApiProperty({ example: 'Grace Adeyemi' })
  @IsString()
  @MinLength(2)
  @MaxLength(160)
  fullName: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  @MaxLength(32)
  phone?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsEmail()
  email?: string;
  @ApiPropertyOptional({ enum: ['male', 'female'] })
  @IsOptional()
  @IsString()
  gender?: string;
  @ApiPropertyOptional({ example: '1990-04-12' })
  @IsOptional()
  @IsDateString()
  dateOfBirth?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  address?: string;
  @ApiPropertyOptional({ enum: ['single', 'married', 'widowed', 'divorced'] })
  @IsOptional()
  @IsString()
  maritalStatus?: string;
  @ApiPropertyOptional()
  @IsOptional()
  @IsString()
  department?: string;
  @ApiPropertyOptional({ example: '2020-01-05' })
  @IsOptional()
  @IsDateString()
  dateJoined?: string;
  @ApiProperty({
    description: 'The unit whose register holds this member',
    format: 'uuid',
  })
  @IsUUID()
  orgUnitId: string;
  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  clientUuid?: string;
}
export class UpdateMemberDto extends PartialType(CreateMemberDto) {
  @ApiPropertyOptional()
  @IsOptional()
  @IsBoolean()
  isActive?: boolean;

  @ApiPropertyOptional({
    type: 'integer',
    minimum: 1,
    description:
      'Version the edit is based on (Phase 4.2). The edit still wins; the ' +
      'overwritten values are recorded as a conflict.',
  })
  @IsOptional()
  @IsInt()
  @Min(1)
  version?: number;

  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  clientUuid?: string;
}
export class ListMembersQuery {
  @ApiPropertyOptional({ format: 'uuid' })
  @IsOptional()
  @IsUUID()
  unitId?: string;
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

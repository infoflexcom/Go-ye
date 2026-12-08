import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';

export type PrivacyEntity = 'converts' | 'members';

export class ConsentRecordDto {
  @ApiProperty({
    enum: ['granted', 'withdrawn', 'reaffirmed'],
    example: 'withdrawn',
  })
  @IsIn(['granted', 'withdrawn', 'reaffirmed'])
  action: 'granted' | 'withdrawn' | 'reaffirmed';

  @ApiPropertyOptional({ example: 'Asked us to stop calling' })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  note?: string;
}

export class EraseDto {
  @ApiPropertyOptional({ example: 'Called the parish office and asked' })
  @IsOptional()
  @IsString()
  @MaxLength(500)
  reason?: string;
}

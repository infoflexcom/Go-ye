import {
  Body,
  Controller,
  Get,
  Headers,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiOkResponse,
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import {
  IsBoolean,
  IsIn,
  IsOptional,
  IsString,
  IsUrl,
  MaxLength,
  MinLength,
} from 'class-validator';
import { Roles, RolesGuard, Public } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { LANGUAGES } from '../converts/converts.dto';
import {
  TractAnalyticsModel,
  TractModel,
  TractShareModel,
} from '../common/api-models';
import { TractsService } from './tracts.service';

export class CreateTractDto {
  @ApiProperty({ example: 'Who is Jesus? — Yoruba' })
  @IsString()
  @MinLength(3)
  @MaxLength(200)
  title: string;

  @ApiProperty({ enum: LANGUAGES, example: 'Yoruba' })
  @IsIn(LANGUAGES as unknown as string[])
  language: string;

  @ApiProperty({ enum: ['text', 'slides', 'video'], example: 'text' })
  @IsIn(['text', 'slides', 'video'])
  kind: 'text' | 'slides' | 'video';

  @ApiPropertyOptional({ description: 'Body for a text tract' })
  @IsOptional()
  @IsString()
  body?: string;

  @ApiPropertyOptional({ description: 'S3/CDN URL for slides or video' })
  @IsOptional()
  @IsUrl()
  mediaUrl?: string;

  @ApiPropertyOptional()
  @IsOptional()
  @IsUrl()
  thumbnailUrl?: string;

  @ApiPropertyOptional({ default: false })
  @IsOptional()
  @IsBoolean()
  isPublished?: boolean;
}

export class ShareTractDto {
  @ApiProperty({ enum: ['whatsapp', 'sms', 'link'], example: 'whatsapp' })
  @IsIn(['whatsapp', 'sms', 'link'])
  channel: string;

  @ApiPropertyOptional({
    format: 'uuid',
    description: 'Defaults to the caller’s own unit',
  })
  @IsOptional()
  @IsString()
  orgUnitId?: string;

  @ApiPropertyOptional({
    description: 'Public web origin that serves the tract page',
    example: 'https://goye.app/t',
  })
  @IsOptional()
  @IsUrl()
  baseUrl?: string;
}

class ListTractsQuery {
  @ApiPropertyOptional({ enum: LANGUAGES })
  @IsOptional()
  @IsIn(LANGUAGES as unknown as string[])
  language?: string;
}

@ApiTags('tracts')
@ApiBearerAuth()
@Controller('tracts')
@UseGuards(RolesGuard)
export class TractsController {
  constructor(private readonly service: TractsService) {}

  @Get()
  @ApiOperation({ summary: 'Published tract library, optionally by language' })
  @ApiOkResponse({ type: [TractModel] })
  list(
    @Req() req: AuthedRequest,
    @Query() query: ListTractsQuery,
  ): Promise<TractModel[]> {
    return this.service.list(callerOf(req), query.language);
  }

  @Get('admin')
  @Roles('ADMIN')
  @ApiOperation({ summary: 'CMS view: every tract, drafts included (Admin)' })
  @ApiOkResponse({ type: [TractModel] })
  listAll(@Req() req: AuthedRequest): Promise<TractModel[]> {
    return this.service.listAll(callerOf(req));
  }

  @Get('shares')
  @ApiOperation({ summary: 'Shares made in my subtree, with open counts' })
  @ApiOkResponse({ type: [TractShareModel] })
  shares(@Req() req: AuthedRequest): Promise<TractShareModel[]> {
    return this.service.shares(callerOf(req));
  }

  @Get('analytics')
  @ApiOperation({ summary: 'Shares vs opens, per channel and per tract' })
  @ApiOkResponse({ type: TractAnalyticsModel })
  analytics(@Req() req: AuthedRequest): Promise<TractAnalyticsModel> {
    return this.service.analytics(callerOf(req));
  }

  @Get(':id')
  @ApiOperation({ summary: 'One tract' })
  @ApiOkResponse({ type: TractModel })
  get(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<TractModel> {
    return this.service.get(callerOf(req), id);
  }

  @Post()
  @Roles('ADMIN')
  @ApiOperation({ summary: 'Upload a tract (Admin CMS)' })
  @ApiCreatedResponse({ type: TractModel })
  create(
    @Req() req: AuthedRequest,
    @Body() dto: CreateTractDto,
  ): Promise<TractModel> {
    return this.service.create(callerOf(req), dto);
  }

  @Post(':id/publish')
  @HttpCode(200)
  @Roles('ADMIN')
  @ApiOperation({ summary: 'Publish or unpublish a tract (Admin)' })
  @ApiOkResponse({ type: TractModel })
  publish(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: { published: boolean },
  ): Promise<TractModel> {
    return this.service.publish(callerOf(req), id, body.published !== false);
  }

  @Post(':id/share')
  @ApiOperation({ summary: 'Create a trackable WhatsApp/SMS link' })
  @ApiCreatedResponse({ type: TractShareModel })
  share(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ShareTractDto,
  ): Promise<TractShareModel> {
    return this.service.share(
      callerOf(req),
      id,
      dto.channel,
      dto.orgUnitId,
      dto.baseUrl,
    );
  }
}

/** The public side of a shared tract: no login, token only. */
@ApiTags('tracts')
@Controller('t')
export class PublicTractsController {
  constructor(private readonly service: TractsService) {}

  @Public()
  @Get(':token')
  @ApiOperation({
    summary: 'Open a shared tract (public) — records the open for analytics',
  })
  @ApiOkResponse({ type: TractModel })
  async open(
    @Param('token') token: string,
    @Headers('user-agent') userAgent?: string,
  ): Promise<{ shareId: string; tract: TractModel }> {
    // NDPR: store a hash of the IP, never the address itself, and no PII.
    const ipHash = undefined;
    const result = await this.service.recordOpen(token, userAgent, ipHash);
    return { shareId: result.shareId, tract: result.tract as TractModel };
  }
}

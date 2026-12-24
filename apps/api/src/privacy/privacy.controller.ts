import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { RolesGuard } from '../auth/guards';
import {
  ConsentModel,
  ConsentResultModel,
  ConsentTextModel,
  ErasureResultModel,
  PersonExportModel,
  RetentionCandidateModel,
  RetentionPolicyModel,
} from '../common/api-models';
import { ConsentRecordDto, EraseDto, PrivacyEntity } from './privacy.dto';
import {
  CONSENT_TEXT,
  CONSENT_TEXT_VERSION,
  PrivacyService,
} from './privacy.service';

/**
 * Phase 4.3 — the data-subject endpoints.
 *
 * Keyed by an explicit `:entity` (`converts` | `members`) rather than two parallel
 * controllers: the consent wording, the erasure rules and the retention policy are
 * the same promises for both, and duplicating them is how one of the two ends up
 * out of date.
 */
@ApiTags('privacy')
@ApiBearerAuth()
@Controller('privacy')
@UseGuards(RolesGuard)
export class PrivacyController {
  constructor(private readonly privacy: PrivacyService) {}

  @Get('consent-text')
  @ApiOperation({
    summary: 'The consent wording currently in force (shown before any form)',
  })
  @ApiOkResponse({ type: ConsentTextModel })
  consentText(): ConsentTextModel {
    return { version: CONSENT_TEXT_VERSION, text: CONSENT_TEXT };
  }

  @Get('retention')
  @ApiOperation({
    summary: 'Retention policy as data, so the app can state it honestly',
  })
  @ApiOkResponse({ type: [RetentionPolicyModel] })
  retention(@Req() req: AuthedRequest): Promise<RetentionPolicyModel[]> {
    return this.privacy.retentionPolicy(callerOf(req)) as unknown as Promise<
      RetentionPolicyModel[]
    >;
  }

  @Get('retention/candidates')
  @ApiOperation({
    summary: 'How many rows the next retention run would remove, per table',
  })
  @ApiOkResponse({ type: [RetentionCandidateModel] })
  retentionCandidates(
    @Req() req: AuthedRequest,
  ): Promise<RetentionCandidateModel[]> {
    return this.privacy.retentionCandidates(callerOf(req)) as Promise<
      RetentionCandidateModel[]
    >;
  }

  @Get(':entity/:id/consent')
  @ApiOperation({ summary: 'Consent state and full history for one person' })
  @ApiOkResponse({ type: ConsentModel })
  consent(
    @Req() req: AuthedRequest,
    @Param('entity') entity: string,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<ConsentModel> {
    return this.privacy.consent(
      callerOf(req),
      checkedEntity(entity),
      id,
    ) as Promise<ConsentModel>;
  }

  @Post(':entity/:id/consent')
  @ApiOperation({
    summary: 'Record a consent event (granted / withdrawn / reaffirmed)',
  })
  @ApiCreatedResponse({
    type: ConsentResultModel,
    description:
      'Event recorded; the record flag is updated in the same transaction.',
  })
  recordConsent(
    @Req() req: AuthedRequest,
    @Param('entity') entity: string,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: ConsentRecordDto,
  ): Promise<{ ok: true; action: string; textVersion: string }> {
    return this.privacy.recordConsent(
      callerOf(req),
      checkedEntity(entity),
      id,
      dto.action,
      dto.note,
    );
  }

  @Get(':entity/:id/export')
  @ApiOperation({
    summary: 'Everything held about one person, as one JSON document',
  })
  @ApiOkResponse({ type: PersonExportModel })
  exportPerson(
    @Req() req: AuthedRequest,
    @Param('entity') entity: string,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<PersonExportModel> {
    return this.privacy.exportPerson(
      callerOf(req),
      checkedEntity(entity),
      id,
    ) as Promise<PersonExportModel>;
  }

  @Post(':entity/:id/erase')
  @ApiOperation({
    summary:
      'One-tap "remove my data": clears every identifying field, keeps the ' +
      'counts and the audit row',
  })
  @ApiCreatedResponse({ type: ErasureResultModel })
  erase(
    @Req() req: AuthedRequest,
    @Param('entity') entity: string,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: EraseDto,
  ): Promise<ErasureResultModel> {
    return this.privacy.erase(
      callerOf(req),
      checkedEntity(entity),
      id,
      dto.reason,
    ) as Promise<ErasureResultModel>;
  }
}

/** A path segment is user input: an unknown entity is a 400, not a 500. */
function checkedEntity(value: string): PrivacyEntity {
  if (value !== 'converts' && value !== 'members') {
    throw new BadRequestException({
      code: 'unknown_entity',
      message: 'entity must be converts or members',
    });
  }
  return value;
}

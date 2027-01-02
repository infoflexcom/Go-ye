import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { ApiOkResponse, ApiOperation, ApiTags } from '@nestjs/swagger';
import { IsIn, IsOptional, IsString, MaxLength } from 'class-validator';
import { Public } from '../auth/guards';
import { ThrottlerGuard } from '@nestjs/throttler';
import { UpdateCheckModel } from '../common/api-models';
import { ReleasesService } from './releases.service';

export const PLATFORMS = ['android', 'ios', 'windows'] as const;
export type Platform = (typeof PLATFORMS)[number];

class CheckQuery {
  @IsIn(PLATFORMS as unknown as string[])
  platform: Platform;

  @IsString()
  @MaxLength(40)
  version: string;

  @IsOptional()
  @IsString()
  @MaxLength(40)
  build?: string;
}

/**
 * Phase 6.5 — "is there a newer app than the one I am running?".
 *
 * Public on purpose. The check happens on the splash screen, before anyone has
 * signed in, and a leader on a phone whose app is too old to reach the API needs
 * this call to be the one that still works. It returns no personal data and no
 * per-user information, so there is nothing to protect.
 *
 * It answers with a URL plus a build number; it does not push an update. A
 * forced update is the `minimumVersion` field — the client must honour it, and
 * the reason it exists is that a stuck old client and a moved schema look
 * identical from the phone, which is a support call nobody can win.
 */
@ApiTags('releases')
@Controller('releases')
@UseGuards(ThrottlerGuard)
export class ReleasesController {
  constructor(private readonly releases: ReleasesService) {}

  @Public()
  @Get('latest')
  @ApiOperation({
    summary:
      'Latest published release for a platform, and whether this build must update',
  })
  @ApiOkResponse({ type: UpdateCheckModel })
  check(@Query() query: CheckQuery): UpdateCheckModel {
    return this.releases.check(query.platform, query.version, query.build);
  }
}

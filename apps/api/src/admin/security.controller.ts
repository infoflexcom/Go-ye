import {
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
import { Roles, RolesGuard } from '../auth/guards';
import { SecuritySettingsModel, UnlockResultModel } from '../common/api-models';
import { SecurityService } from './security.service';

/**
 * Phase 4.4 — what the deployment is actually running with, and the one manual
 * remedy for a lockout: an Admin clearing it after the person has been
 * identified over the phone.
 *
 * Admin-only. The settings are not secrets (no key material), but a list of
 * security controls is a map of what to try next.
 */
@ApiTags('security')
@ApiBearerAuth()
@Controller('security')
@UseGuards(RolesGuard)
@Roles('ADMIN')
export class SecurityController {
  constructor(private readonly security: SecurityService) {}

  @Get('settings')
  @ApiOperation({
    summary: 'Security settings in force, plus any production-boot problems',
  })
  @ApiOkResponse({ type: SecuritySettingsModel })
  settings(@Req() req: AuthedRequest): Promise<SecuritySettingsModel> {
    return this.security.settings(callerOf(req));
  }

  @Post('users/:id/unlock')
  @ApiOperation({
    summary: 'Clear a lockout after the user has been identified offline',
  })
  @ApiCreatedResponse({ type: UnlockResultModel })
  unlock(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<UnlockResultModel> {
    return this.security.unlock(callerOf(req), id);
  }
}

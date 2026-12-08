import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiNoContentResponse,
  ApiOkResponse,
  ApiOperation,
  ApiProperty,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsString, MaxLength, MinLength } from 'class-validator';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { Roles, RolesGuard } from '../auth/guards';
import { MessageUsageReportModel } from '../common/api-models';
import { DbService } from '../db/db.service';
import { MessagingService } from './messaging.service';

export class RegisterDeviceDto {
  @ApiProperty({ description: 'FCM registration token from the device' })
  @IsString()
  @MinLength(20)
  @MaxLength(4096)
  token: string;

  @ApiProperty({ enum: ['android', 'ios', 'windows'], example: 'android' })
  @IsIn(['android', 'ios', 'windows'])
  platform: 'android' | 'ios' | 'windows';
}

/**
 * Outbound message administration and device registration (Phase 4.1 / 4.6).
 *
 * Usage is Admin-only: it reveals how much the church is spending per channel,
 * which is HQ business, not a parish's. Device tokens are per user and scoped by
 * RLS (`user_id = app_user_id()`), so one account can never read or delete
 * another's push endpoint.
 */
@ApiTags('notifications')
@ApiBearerAuth()
@Controller('notifications')
@UseGuards(RolesGuard)
export class NotificationsController {
  constructor(
    private readonly messaging: MessagingService,
    private readonly db: DbService,
  ) {}

  @Get('usage')
  @Roles('ADMIN')
  @ApiOperation({
    summary: 'Monthly message spend and remaining cap per channel (Admin)',
  })
  @ApiOkResponse({ type: MessageUsageReportModel })
  usage(): Promise<MessageUsageReportModel> {
    return this.messaging.usageReport();
  }

  @Post('devices')
  @ApiOperation({ summary: 'Register (or refresh) this device for push' })
  @ApiCreatedResponse({ description: 'Registered.' })
  async register(
    @Req() req: AuthedRequest,
    @Body() dto: RegisterDeviceDto,
  ): Promise<{ ok: true }> {
    const user = callerOf(req);
    // One token, one user. An upsert of your own token refreshes `last_seen`; a
    // token that belongs to someone else is a 409 (unique violation, mapped by
    // DatabaseErrorFilter), never a silent takeover — a handset that changes
    // hands must sign out, which deletes the row.
    await this.db.asUser(user.id, async (c) => {
      await c.query(
        `INSERT INTO device_tokens (user_id, token, platform)
         VALUES ($1, $2, $3)
         ON CONFLICT (token) DO UPDATE
           SET last_seen = now(),
               platform = EXCLUDED.platform
         WHERE device_tokens.user_id = EXCLUDED.user_id`,
        [user.id, dto.token, dto.platform],
      );
    });
    return { ok: true };
  }

  @Delete('devices/:token')
  @HttpCode(204)
  @ApiOperation({ summary: 'Forget this device (sign-out)' })
  @ApiNoContentResponse({ description: 'Removed; no body.' })
  async unregister(
    @Req() req: AuthedRequest,
    @Param('token') token: string,
  ): Promise<void> {
    const user = callerOf(req);
    await this.db.asUser(user.id, async (c) => {
      await c.query('DELETE FROM device_tokens WHERE token = $1', [token]);
    });
  }
}

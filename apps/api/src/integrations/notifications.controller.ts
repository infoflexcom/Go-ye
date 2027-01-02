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

export type RegisterOutcome = 'created' | 'refreshed' | 'taken_over';

export class RegisterDeviceResult {
  @ApiProperty({ example: true })
  ok: boolean;

  @ApiProperty({
    enum: ['created', 'refreshed', 'taken_over'],
    description:
      'created: new row. refreshed: this user already held it. taken_over: it moved from another user.',
  })
  outcome: RegisterOutcome;
}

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
  @ApiOperation({
    summary:
      'Register this device for push. A token another user held is taken over by the caller.',
  })
  @ApiCreatedResponse({ type: RegisterDeviceResult })
  async register(
    @Req() req: AuthedRequest,
    @Body() dto: RegisterDeviceDto,
  ): Promise<RegisterDeviceResult> {
    const user = callerOf(req);
    // One token, one holder. The caller either creates the row, refreshes its
    // own, or takes over a token another user held (the phone changed hands).
    // The cross-user step is done by device_token_register (migration 027), the
    // only place that may move a row between users; RLS is not widened.
    const outcome = await this.db.asUser(user.id, async (c) => {
      const r = await c.query<{ outcome: RegisterOutcome }>(
        'SELECT device_token_register($1, $2) AS outcome',
        [dto.token, dto.platform],
      );
      return r.rows[0].outcome;
    });
    return { ok: true, outcome };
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

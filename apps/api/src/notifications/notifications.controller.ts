import {
  Controller,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { Roles, RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import {
  DispatchSummary,
  NotificationRow,
  NotificationsService,
} from './notifications.service';

@ApiTags('notifications')
@ApiBearerAuth()
@Controller('notifications')
@UseGuards(RolesGuard)
export class NotificationsController {
  constructor(private readonly service: NotificationsService) {}

  @Get()
  @ApiOperation({
    summary: 'My in-app notifications (unread first). Push is not sent.',
  })
  list(@Req() req: AuthedRequest): Promise<NotificationRow[]> {
    return this.service.list(callerOf(req));
  }

  @Post(':id/read')
  @HttpCode(200)
  @ApiOperation({ summary: 'Mark one of my notifications as read' })
  markRead(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<NotificationRow> {
    return this.service.markRead(callerOf(req), id);
  }

  @Post('dispatch')
  @HttpCode(200)
  @Roles('ADMIN')
  @ApiOperation({
    summary:
      'Send pending push notifications now (Admin, manual). The scheduler runs the same dispatch every minute, so this is for a manual nudge. Reports what was sent and what waits for credentials.',
  })
  dispatch(): Promise<DispatchSummary> {
    return this.service.dispatchPending();
  }
}

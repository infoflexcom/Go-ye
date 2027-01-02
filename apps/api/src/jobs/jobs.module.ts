import { Module } from '@nestjs/common';
import { FollowupModule } from '../followup/followup.module';
import { NotificationsModule } from '../notifications/notifications.module';
import { JobsService } from './jobs.service';

@Module({
  imports: [NotificationsModule, FollowupModule],
  providers: [JobsService],
  exports: [JobsService],
})
export class JobsModule {}

import { Module } from '@nestjs/common';
import { NotificationsController } from './notifications.controller';
import { IntegrationsModule } from '../integrations/integrations.module';
import { NotificationsService } from './notifications.service';

@Module({
  imports: [IntegrationsModule],
  controllers: [NotificationsController],
  providers: [NotificationsService],
  exports: [NotificationsService],
})
export class NotificationsModule {}

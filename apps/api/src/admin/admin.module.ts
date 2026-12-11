import { Module } from '@nestjs/common';
import { StatsModule } from '../stats/stats.module';
import { AdminController } from './admin.controller';
import { SecurityController } from './security.controller';
import { SecurityService } from './security.service';

@Module({
  imports: [StatsModule],
  controllers: [AdminController, SecurityController],
  providers: [SecurityService],
})
export class AdminModule {}

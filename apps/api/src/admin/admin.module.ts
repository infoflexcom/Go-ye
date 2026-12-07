import { Module } from '@nestjs/common';
import { StatsModule } from '../stats/stats.module';
import { AdminController } from './admin.controller';

@Module({
  imports: [StatsModule],
  controllers: [AdminController],
})
export class AdminModule {}

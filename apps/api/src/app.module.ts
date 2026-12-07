import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { ThrottlerModule } from '@nestjs/throttler';
import { AdminModule } from './admin/admin.module';
import { AuthModule } from './auth/auth.module';
import { ConvertsModule } from './converts/converts.module';
import { DashboardsModule } from './dashboards/dashboards.module';
import { FollowupModule } from './followup/followup.module';
import { DbModule } from './db/db.module';
import { HealthController } from './health/health.controller';
import { MembersModule } from './members/members.module';
import { OrgUnitsModule } from './org-units/org-units.module';
import { StatsModule } from './stats/stats.module';
import { TractsModule } from './tracts/tracts.module';
import { UsersModule } from './users/users.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    // Global default: 100 requests / minute / IP. Login routes tighten this.
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 100 }]),
    DbModule,
    AuthModule,
    OrgUnitsModule,
    UsersModule,
    ConvertsModule,
    MembersModule,
    StatsModule,
    AdminModule,
    DashboardsModule,
    FollowupModule,
    TractsModule,
  ],
  controllers: [HealthController],
})
export class AppModule {}

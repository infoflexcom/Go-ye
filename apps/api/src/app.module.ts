import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { ThrottlerModule } from '@nestjs/throttler';
import { AdminModule } from './admin/admin.module';
import { AuthModule } from './auth/auth.module';
import { ConvertsModule } from './converts/converts.module';
import { DashboardsModule } from './dashboards/dashboards.module';
import { FollowupModule } from './followup/followup.module';
import { DbModule } from './db/db.module';
import { CommonModule } from './common/common.module';
import { HealthController } from './health/health.controller';
import { IntegrationsModule } from './integrations/integrations.module';
import { JobsModule } from './jobs/jobs.module';
import { MembersModule } from './members/members.module';
import { NotificationsModule } from './notifications/notifications.module';
import { OrgUnitsModule } from './org-units/org-units.module';
import { PrivacyModule } from './privacy/privacy.module';
import { ReleasesModule } from './releases/releases.module';
import { StatsModule } from './stats/stats.module';
import { KpisModule } from './kpis/kpis.module';
import { FeedbackModule } from './feedback/feedback.module';
import { MonitoringModule } from './monitoring/monitoring.module';
import { SyncModule } from './sync/sync.module';
import { TractsModule } from './tracts/tracts.module';
import { UsersModule } from './users/users.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    // Global default: 100 requests / minute / IP. Login routes tighten this.
    ThrottlerModule.forRoot([{ ttl: 60_000, limit: 100 }]),
    CommonModule,
    DbModule,
    IntegrationsModule,
    AuthModule,
    OrgUnitsModule,
    UsersModule,
    ConvertsModule,
    MembersModule,
    NotificationsModule,
    StatsModule,
    KpisModule,
    MonitoringModule,
    FeedbackModule,
    AdminModule,
    DashboardsModule,
    FollowupModule,
    TractsModule,
    SyncModule,
    PrivacyModule,
    ReleasesModule,
    JobsModule,
  ],
  controllers: [HealthController],
})
export class AppModule {}

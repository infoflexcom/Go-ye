import { MiddlewareConsumer, Module, NestModule } from '@nestjs/common';
import { APP_INTERCEPTOR } from '@nestjs/core';
import { IntegrationsModule } from '../integrations/integrations.module';
import { MetricsInterceptor } from './metrics.interceptor';
import { MetricsMiddleware } from './metrics.middleware';
import { MetricsService } from './metrics.service';
import { MonitoringController } from './monitoring.controller';
import { OperationsService } from './operations.service';

/**
 * Phase 8.2 — metrics collection and the operational report.
 *
 * The interceptor is registered here as a global `APP_INTERCEPTOR` rather than
 * in `main.ts` so that every test that builds `AppModule` gets it too: metrics
 * that only exist in production are metrics nobody has ever seen working.
 *
 * `IntegrationsModule` is imported for `MessageQuotaService`, which owns the
 * caps and the `message_usage` rows the cost monitor reads.
 */
@Module({
  imports: [IntegrationsModule],
  controllers: [MonitoringController],
  providers: [
    MetricsService,
    OperationsService,
    MetricsMiddleware,
    { provide: APP_INTERCEPTOR, useClass: MetricsInterceptor },
  ],
  exports: [MetricsService],
})
export class MonitoringModule implements NestModule {
  /**
   * Applied to every route. The middleware itself decides whether the request
   * was routed; it is not "all requests" in the counting sense but "all requests,
   * of which the unrouted ones are recorded here".
   */
  configure(consumer: MiddlewareConsumer): void {
    consumer.apply(MetricsMiddleware).forRoutes('*');
  }
}

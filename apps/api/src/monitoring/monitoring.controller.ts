import { Controller, Get, Header, Query, Req, UseGuards } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiProduces,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsInt, IsOptional, Max, Min } from 'class-validator';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { Public, Roles, RolesGuard } from '../auth/guards';
import { OperationsReportModel } from '../common/api-models';
import { MetricsService } from './metrics.service';
import { OperationsReport, OperationsService } from './operations.service';

class OperationsQuery {
  @ApiPropertyOptional({
    type: 'integer',
    default: 24,
    minimum: 1,
    maximum: 720,
    description: 'How many hours back the sync window reaches.',
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(1)
  @Max(720)
  windowHours?: number;
}

/**
 * Phase 8.2 — operational monitoring.
 *
 * Two endpoints with deliberately different audiences:
 *
 *  - `GET /metrics` is for a scraper. It is `@Public` because a Prometheus
 *    sidecar has no user account, and it carries route patterns, counts and
 *    timings only — never a user, an id, a query string or a record. There is
 *    nothing in it worth authenticating for, and requiring a token would mean
 *    putting one in a scraper's config file.
 *  - `GET /operations` is for a person: Admin-only, because it names the busiest
 *    table and the month's spend. It is the screen behind the alert, not the
 *    alert itself.
 */
@ApiTags('monitoring')
@Controller()
export class MonitoringController {
  constructor(
    private readonly metrics: MetricsService,
    private readonly ops: OperationsService,
  ) {}

  @Public()
  @Get('metrics')
  @ApiOperation({
    summary:
      'Prometheus-format metrics: uptime, request counts, latency, errors',
  })
  @ApiProduces('text/plain')
  @Header('content-type', 'text/plain; version=0.0.4; charset=utf-8')
  @Header('cache-control', 'no-store')
  metricsText(): string {
    return this.metrics.toPrometheus();
  }

  @Get('operations')
  @ApiBearerAuth()
  @UseGuards(RolesGuard)
  @Roles('ADMIN')
  @ApiOperation({
    summary:
      'Database health, sync backlog and message spend, each with a status of ok/warn/critical',
  })
  @ApiOkResponse({ type: OperationsReportModel })
  operations(
    @Req() req: AuthedRequest,
    @Query() query: OperationsQuery,
  ): Promise<OperationsReport> {
    return this.ops.report(callerOf(req), query.windowHours ?? 24);
  }
}

import { Controller, Get, Query, Req, Res, UseGuards } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiProduces,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsOptional, IsUUID, Matches } from 'class-validator';
import { Response } from 'express';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { Roles, RolesGuard } from '../auth/guards';
import { KpiReportModel } from '../common/api-models';
import { KpiReport, KpisService } from './kpis.service';

class PeriodQuery {
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, { message: 'from must be YYYY-MM-DD' })
  from?: string;

  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, { message: 'to must be YYYY-MM-DD' })
  to?: string;

  @IsOptional()
  @Matches(/^\d{4}-?Q[1-4]$/i, { message: 'quarter must look like 2026-Q1' })
  quarter?: string;

  @IsOptional()
  @Matches(/^\d{4}$/, { message: 'year must be four digits' })
  year?: string;

  @IsOptional()
  @IsUUID()
  countryId?: string;
}

class ExportQuery extends PeriodQuery {
  @IsOptional()
  @IsIn(['csv', 'xlsx'])
  format?: 'csv' | 'xlsx';
}

/**
 * Phase 8.1 — the Directorate's quarterly and annual report.
 *
 * Admin-only, like the rest of the administrative surface. The Directorate is
 * read by an Admin account, and a leader's numbers arrive through their own
 * dashboard, which is scoped by RLS. There is deliberately no "my unit" variant
 * here: a report that is printed should be about the church, not about the
 * person printing it.
 */
@ApiTags('kpis')
@ApiBearerAuth()
@Controller('kpis')
@UseGuards(RolesGuard)
@Roles('ADMIN')
export class KpisController {
  constructor(private readonly service: KpisService) {}

  @Get('report')
  @ApiOperation({
    summary:
      'Quarterly or annual KPI report: totals, per country, and per region, with the 60% follow-up target stated and judged',
  })
  @ApiOkResponse({ type: KpiReportModel })
  report(
    @Req() req: AuthedRequest,
    @Query() query: PeriodQuery,
  ): Promise<KpiReport> {
    const period = this.service.period(query);
    return this.service.report(callerOf(req), period, query.countryId);
  }

  @Get('report/export')
  @ApiOperation({
    summary: 'The same report as CSV or an Excel-compatible spreadsheet',
  })
  @ApiProduces('text/csv', 'application/vnd.ms-excel')
  async export(
    @Req() req: AuthedRequest,
    @Query() query: ExportQuery,
    @Res() res: Response,
  ): Promise<void> {
    const period = this.service.period(query);
    const report = await this.service.report(
      callerOf(req),
      period,
      query.countryId,
    );
    const slug = period.label.replace(/[^A-Za-z0-9]+/g, '-');
    if ((query.format ?? 'csv') === 'xlsx') {
      res
        .status(200)
        .setHeader('content-type', 'application/vnd.ms-excel; charset=utf-8')
        .setHeader(
          'content-disposition',
          `attachment; filename="goye-kpi-${slug}.xls"`,
        )
        .send(this.service.toSpreadsheetXml(report));
      return;
    }
    res
      .status(200)
      .setHeader('content-type', 'text/csv; charset=utf-8')
      .setHeader(
        'content-disposition',
        `attachment; filename="goye-kpi-${slug}.csv"`,
      )
      .send(this.service.toCsv(report));
  }
}

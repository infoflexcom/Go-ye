import { Controller, Get, Query, Req, Res, UseGuards } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiProduces,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsOptional, IsUUID, Matches } from 'class-validator';
import { Response } from 'express';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { RolesGuard } from '../auth/guards';
import { KpiReportModel } from '../common/api-models';
import { renderKpiReportPdf } from './kpi-pdf';
import { KpiReport, KpisService } from './kpis.service';

/**
 * The period, and the optional country scope.
 *
 * Every field carries `@ApiPropertyOptional` as well as its validator: without
 * the decorator Nest's Swagger module leaves query parameters out of the spec
 * entirely, and the generated Dart client then exposes `kpisControllerReport()`
 * with no arguments — a report the app could ask for only for "now", which is
 * not a report at all. The decorator is what makes the parameters real.
 */
class PeriodQuery {
  @ApiPropertyOptional({
    example: '2026-01-01',
    description: 'Start of an explicit window, inclusive (with `to`).',
  })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, { message: 'from must be YYYY-MM-DD' })
  from?: string;

  @ApiPropertyOptional({
    example: '2026-03-31',
    description: 'End of an explicit window, inclusive (with `from`).',
  })
  @IsOptional()
  @Matches(/^\d{4}-\d{2}-\d{2}$/, { message: 'to must be YYYY-MM-DD' })
  to?: string;

  @ApiPropertyOptional({
    example: '2026-Q1',
    description: 'A calendar quarter: 2026-Q1, or 2026q1.',
  })
  @IsOptional()
  @Matches(/^\d{4}-?Q[1-4]$/i, { message: 'quarter must look like 2026-Q1' })
  quarter?: string;

  @ApiPropertyOptional({
    example: '2026',
    description: 'A calendar year, 1 January to 31 December.',
  })
  @IsOptional()
  @Matches(/^\d{4}$/, { message: 'year must be four digits' })
  year?: string;

  @ApiPropertyOptional({
    format: 'uuid',
    description:
      'Admin only: limit the report to one country. Ignored for non-Admin callers, whose report is always their own unit and below.',
  })
  @IsOptional()
  @IsUUID()
  countryId?: string;
}

class ExportQuery extends PeriodQuery {
  @ApiPropertyOptional({
    enum: ['csv', 'xlsx', 'pdf'],
    default: 'csv',
    description:
      'csv and xlsx are machine-readable; pdf is the one a Directorate meeting reads. ' +
      'All three carry the same figures from one query.',
  })
  @IsOptional()
  @IsIn(['csv', 'xlsx', 'pdf'])
  format?: 'csv' | 'xlsx' | 'pdf';
}

/**
 * Phase 8.1 — the Directorate's quarterly and annual report.
 *
 * Scope is enforced in the service, not by excluding non-Admins outright.
 * Admin reads the Directorate shapes (global, or one country). Every other
 * signed-in user gets the same report pinned to their own org unit and below
 * (`scope: 'unit'`), so a leader can print their quarter without ever being
 * handed the church-wide totals. A `countryId` from a non-Admin is ignored
 * rather than honoured, because honouring it could only widen their scope.
 */
@ApiTags('kpis')
@ApiBearerAuth()
@Controller('kpis')
@UseGuards(RolesGuard)
export class KpisController {
  constructor(private readonly service: KpisService) {}

  @Get('report')
  @ApiOperation({
    summary:
      'Quarterly or annual KPI report: Admin sees totals by country and region; other users see their own unit and below. The 60% follow-up target is stated and judged',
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
    summary: 'The same report as CSV, an Excel spreadsheet, or a PDF',
  })
  @ApiProduces('text/csv', 'application/vnd.ms-excel', 'application/pdf')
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

    if ((query.format ?? 'csv') === 'pdf') {
      // Streamed straight to the response: pdfkit writes chunks as the layout runs,
      // so nothing buffered grows with the number of countries in the report.
      res
        .status(200)
        .setHeader('content-type', 'application/pdf')
        .setHeader(
          'content-disposition',
          `attachment; filename="goye-kpi-${slug}.pdf"`,
        );
      const doc = renderKpiReportPdf(report);
      doc.pipe(res);
      return;
    }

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

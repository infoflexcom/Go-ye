import {
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Query,
  Req,
  Res,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiProduces,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsOptional, IsUUID } from 'class-validator';
import { Response } from 'express';
import { RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { ORG_LEVELS, OrgLevel } from '../org-units/org-units.dto';
import { DashboardModel, UnitChildRowModel } from '../common/api-models';
import { DashboardsService } from './dashboards.service';

class RollupQuery {
  @IsOptional()
  @IsUUID()
  unitId?: string;

  @IsOptional()
  @IsIn(ORG_LEVELS as unknown as string[])
  level?: OrgLevel;
}

class ExportQuery extends RollupQuery {
  @IsOptional()
  @IsIn(['csv', 'xlsx'])
  format?: 'csv' | 'xlsx';
}

@ApiTags('dashboards')
@ApiBearerAuth()
@Controller('dashboards')
@UseGuards(RolesGuard)
export class DashboardsController {
  constructor(private readonly service: DashboardsService) {}

  @Get('me')
  @ApiOperation({
    summary:
      'Every KPI for my unit (own AND including-everything-below), computed from the same rows the lists return',
  })
  @ApiOkResponse({ type: DashboardModel })
  me(
    @Req() req: AuthedRequest,
    @Query() query: RollupQuery,
  ): Promise<DashboardModel> {
    const caller = callerOf(req);
    // Admin has no unit of their own, so "my dashboard" is a roll-up *request*
    // (unitId) or the whole church (no unitId) — never a 404.
    if (query.unitId) return this.service.forUnit(caller, query.unitId);
    if (caller.role === 'ADMIN') return this.service.global(caller.id);
    return this.service.forUnit(caller);
  }

  @Get('unit/:id')
  @ApiOperation({
    summary: 'KPIs for any unit in my scope (tap-to-drill-down)',
  })
  @ApiOkResponse({ type: DashboardModel })
  unit(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<DashboardModel> {
    return this.service.forUnit(callerOf(req), id);
  }

  @Get('children')
  @ApiOperation({
    summary: 'One row per child unit of my own scope — the drill-down table',
  })
  @ApiOkResponse({ type: [UnitChildRowModel] })
  myChildren(@Req() req: AuthedRequest): Promise<UnitChildRowModel[]> {
    return this.service.childrenOf(callerOf(req), null);
  }

  @Get('unit/:id/children')
  @ApiOperation({
    summary:
      'One row per child unit, with totals — what a drill-down table shows',
  })
  @ApiOkResponse({ type: [UnitChildRowModel] })
  children(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<UnitChildRowModel[]> {
    return this.service.childrenOf(callerOf(req), id);
  }

  @Get('export')
  @ApiOperation({
    summary:
      'Export the unit table (own + below) as CSV or Excel-compatible spreadsheet',
  })
  @ApiProduces('text/csv', 'application/vnd.ms-excel')
  async export(
    @Req() req: AuthedRequest,
    @Query() query: ExportQuery,
    @Res() res: Response,
  ): Promise<void> {
    const format = query.format ?? 'csv';
    const rows = await this.service.exportRows(
      callerOf(req),
      query.unitId,
      query.level,
    );
    const stamp = new Date().toISOString().slice(0, 10);
    if (format === 'xlsx') {
      // SpreadsheetML 2003: opens in Excel *and* LibreOffice with no dependency
      // on a binary XLSX writer, which keeps the API image small. See D-20.
      const xml = this.service.toSpreadsheetXml(rows);
      res
        .status(200)
        .setHeader('content-type', 'application/vnd.ms-excel; charset=utf-8')
        .setHeader(
          'content-disposition',
          `attachment; filename="goye-units-${stamp}.xls"`,
        )
        .send(xml);
      return;
    }
    res
      .status(200)
      .setHeader('content-type', 'text/csv; charset=utf-8')
      .setHeader(
        'content-disposition',
        `attachment; filename="goye-units-${stamp}.csv"`,
      )
      .send(this.service.toCsv(rows));
  }
}

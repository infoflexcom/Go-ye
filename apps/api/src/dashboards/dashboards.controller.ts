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
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsOptional, IsUUID } from 'class-validator';
import { Response } from 'express';
import { RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { ORG_LEVELS, OrgLevel } from '../org-units/org-units.dto';
import { DashboardModel, UnitChildRowModel } from '../common/api-models';
import { DashboardsService } from './dashboards.service';

// Every field carries `@ApiPropertyOptional` as well as its validator: without
// the decorator Nest leaves query parameters out of the OpenAPI spec, and the
// generated Dart client then offers no way to pass them. `/dashboards/export`
// shipped with an empty `parameters` list for exactly this reason, and the app
// worked around it by building its query string by hand.
class RollupQuery {
  @ApiPropertyOptional({
    format: 'uuid',
    description: 'One unit; omit for the whole church (Admin only).',
  })
  @IsOptional()
  @IsUUID()
  unitId?: string;

  @ApiPropertyOptional({
    enum: ORG_LEVELS as unknown as string[],
    description: 'Restrict to units at this level.',
  })
  @IsOptional()
  @IsIn(ORG_LEVELS as unknown as string[])
  level?: OrgLevel;
}

class ExportQuery extends RollupQuery {
  @ApiPropertyOptional({ enum: ['csv', 'xlsx'], default: 'csv' })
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

  @Get('descendants')
  @ApiOperation({
    summary:
      'Every unit below my own scope, all levels down (Country sees Region…Parish; Area sees Parish)',
  })
  @ApiOkResponse({ type: [UnitChildRowModel] })
  myDescendants(@Req() req: AuthedRequest): Promise<UnitChildRowModel[]> {
    return this.service.descendantsOf(callerOf(req), null);
  }

  @Get('unit/:id/descendants')
  @ApiOperation({
    summary:
      'Every unit below one unit in my scope, all levels down, with totals',
  })
  @ApiOkResponse({ type: [UnitChildRowModel] })
  descendants(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<UnitChildRowModel[]> {
    return this.service.descendantsOf(callerOf(req), id);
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

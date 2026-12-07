import {
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';
import { Roles, RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import {
  ChurchSummaryModel,
  CountryDrilldownModel,
  CountrySummaryModel,
} from '../common/api-models';
import { StatsService } from '../stats/stats.service';

/**
 * Admin drill-down: Global > Country > Regions > Provinces > Zones > Areas >
 * Parishes > converts. Admin-only; every response carries direct AND subtree
 * totals so the Church can see what HQ registered directly versus what rolled up.
 */
@ApiTags('admin')
@ApiBearerAuth()
@Controller('admin')
@UseGuards(RolesGuard)
@Roles('ADMIN')
export class AdminController {
  constructor(private readonly stats: StatsService) {}

  @Get('countries')
  @ApiOperation({ summary: 'Every country individually, with totals' })
  @ApiOkResponse({ type: [CountrySummaryModel] })
  countries(@Req() req: AuthedRequest): Promise<CountrySummaryModel[]> {
    return this.stats.countries(callerOf(req));
  }

  @Get('countries/:id/regions')
  @ApiOperation({
    summary: "Totals per region under one country + that country's own directs",
  })
  @ApiOkResponse({ type: CountryDrilldownModel })
  regions(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<CountryDrilldownModel> {
    return this.stats.regionsOfCountry(callerOf(req), id);
  }

  @Get('summary')
  @ApiOperation({
    summary:
      'Per-country totals, per-region totals, and the global grand total',
  })
  @ApiOkResponse({ type: ChurchSummaryModel })
  summary(@Req() req: AuthedRequest): Promise<ChurchSummaryModel> {
    return this.stats.globalSummary(callerOf(req));
  }
}

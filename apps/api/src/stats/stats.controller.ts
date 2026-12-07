import {
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { StatsService } from './stats.service';

@ApiTags('stats')
@ApiBearerAuth()
@Controller('stats')
@UseGuards(RolesGuard)
export class StatsController {
  constructor(private readonly service: StatsService) {}

  @Get('me')
  @ApiOperation({
    summary:
      "My dashboard: own unit's direct AND subtree totals (Admin: global grand totals)",
  })
  me(@Req() req: AuthedRequest) {
    return this.service.forMe(callerOf(req));
  }

  @Get('unit/:id')
  @ApiOperation({
    summary: 'Direct and subtree totals for any unit in my scope',
  })
  unit(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.forUnit(callerOf(req), id);
  }

  @Get('unit/:id/verify')
  @ApiOperation({
    summary: 'Compare live counts with the unit_stats cache (drift detector)',
  })
  verify(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.verifyCache(callerOf(req), id);
  }
}

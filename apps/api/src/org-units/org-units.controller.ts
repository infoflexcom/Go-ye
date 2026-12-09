import {
  Body,
  Controller,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiCreatedResponse,
  ApiOkResponse,
  ApiOperation,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsOptional, IsUUID } from 'class-validator';
import { Roles, RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { OrgUnitModel, UnitStatsModel } from '../common/api-models';
import {
  CreateOrgUnitDto,
  MoveOrgUnitDto,
  ORG_LEVELS,
  OrgLevel,
  UpdateOrgUnitDto,
} from './org-units.dto';
import { OrgUnitsService } from './org-units.service';

class ListQuery {
  @IsOptional()
  @IsIn(ORG_LEVELS as unknown as string[])
  level?: OrgLevel;

  @IsOptional()
  @IsUUID()
  parentId?: string;
}

@ApiTags('org-units')
@ApiBearerAuth()
@Controller('org-units')
@UseGuards(RolesGuard)
export class OrgUnitsController {
  constructor(private readonly service: OrgUnitsService) {}

  @Get()
  @ApiOperation({
    summary: "List every org unit inside the caller's subtree (Admin: all)",
    description:
      'Answers a BARE ARRAY, not a paged envelope, and the rows are snake_case ' +
      '(`parent_id`, `is_active`) while every other list endpoint answers ' +
      '`{"data": [...], "page": ...}` in camelCase. This is a known ' +
      'inconsistency, recorded in docs/DECISIONS.md (D-52); it is not changed ' +
      'here because the shipped client reads this shape. Do not add pagination ' +
      'parameters to this route: half a change is worse than none.',
  })
  @ApiOkResponse({ type: [OrgUnitModel] })
  list(
    @Req() req: AuthedRequest,
    @Query() query: ListQuery,
  ): Promise<OrgUnitModel[]> {
    return this.service.list(callerOf(req), query.level, query.parentId);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One org unit (404 if outside your subtree)' })
  @ApiOkResponse({ type: OrgUnitModel })
  get(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<OrgUnitModel> {
    return this.service.get(callerOf(req), id);
  }

  @Get(':id/children')
  @ApiOperation({
    summary: 'Immediate children of a unit — one drill-down step',
  })
  @ApiOkResponse({ type: [OrgUnitModel] })
  children(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<OrgUnitModel[]> {
    return this.service.children(callerOf(req), id);
  }

  @Get(':id/stats')
  @ApiOperation({ summary: 'Direct and subtree totals for a unit' })
  @ApiOkResponse({ type: UnitStatsModel })
  stats(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<UnitStatsModel> {
    return this.service.stats(callerOf(req), id);
  }

  @Post()
  @ApiOperation({
    summary:
      'Create a unit: Admin anywhere, or a leader directly beneath the unit they lead. ' +
      'The parent must be exactly one level above.',
  })
  @ApiCreatedResponse({ type: OrgUnitModel })
  create(
    @Req() req: AuthedRequest,
    @Body() dto: CreateOrgUnitDto,
  ): Promise<OrgUnitModel> {
    return this.service.create(callerOf(req), dto);
  }

  @Patch(':id')
  @ApiOperation({
    summary: 'Rename / re-detail a unit (Admin, or the leader of that unit)',
  })
  @ApiOkResponse({ type: OrgUnitModel })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateOrgUnitDto,
  ): Promise<OrgUnitModel> {
    return this.service.update(callerOf(req), id, dto);
  }

  @Patch(':id/move')
  @Roles('ADMIN')
  @ApiOperation({
    summary:
      'Move a unit (and its whole subtree) under a new parent. Updates paths + roll-ups.',
  })
  @ApiOkResponse({ type: OrgUnitModel })
  move(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: MoveOrgUnitDto,
  ): Promise<OrgUnitModel> {
    return this.service.move(callerOf(req), id, dto.parentId ?? null);
  }
}

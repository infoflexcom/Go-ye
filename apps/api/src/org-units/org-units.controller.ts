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
import { ApiBearerAuth, ApiOperation, ApiTags } from '@nestjs/swagger';
import { IsIn, IsOptional, IsUUID } from 'class-validator';
import { Roles, RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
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
  })
  list(@Req() req: AuthedRequest, @Query() query: ListQuery) {
    return this.service.list(callerOf(req), query.level, query.parentId);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One org unit (404 if outside your subtree)' })
  get(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.get(callerOf(req), id);
  }

  @Get(':id/children')
  @ApiOperation({
    summary: 'Immediate children of a unit — one drill-down step',
  })
  children(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.children(callerOf(req), id);
  }

  @Get(':id/stats')
  @ApiOperation({ summary: 'Direct and subtree totals for a unit' })
  stats(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.stats(callerOf(req), id);
  }

  @Post()
  @Roles('ADMIN')
  @ApiOperation({
    summary: 'Create a unit (Admin). Parent must be exactly one level above.',
  })
  create(@Req() req: AuthedRequest, @Body() dto: CreateOrgUnitDto) {
    return this.service.create(callerOf(req), dto);
  }

  @Patch(':id')
  @Roles('ADMIN')
  @ApiOperation({ summary: 'Rename / re-detail a unit (Admin)' })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateOrgUnitDto,
  ) {
    return this.service.update(callerOf(req), id, dto);
  }

  @Patch(':id/move')
  @Roles('ADMIN')
  @ApiOperation({
    summary:
      'Move a unit (and its whole subtree) under a new parent. Updates paths + roll-ups.',
  })
  move(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: MoveOrgUnitDto,
  ) {
    return this.service.move(callerOf(req), id, dto.parentId ?? null);
  }
}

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
import { RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { ConvertsService } from './converts.service';
import {
  CreateConvertDto,
  ListConvertsQuery,
  PromoteConvertDto,
  UpdateConvertDto,
} from './converts.dto';

@ApiTags('converts')
@ApiBearerAuth()
@Controller('converts')
@UseGuards(RolesGuard)
export class ConvertsController {
  constructor(private readonly service: ConvertsService) {}

  @Get()
  @ApiOperation({
    summary:
      'List converts in your subtree (RLS: own unit + everything below, never siblings)',
  })
  list(@Req() req: AuthedRequest, @Query() query: ListConvertsQuery) {
    return this.service.list(callerOf(req), query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One convert' })
  get(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.get(callerOf(req), id);
  }

  @Get(':id/history')
  @ApiOperation({ summary: 'Stage pipeline history' })
  history(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.history(callerOf(req), id);
  }

  @Post()
  @ApiOperation({
    summary:
      'Register a convert. Any level may create in ITS OWN unit; outside scope = 403.',
  })
  create(@Req() req: AuthedRequest, @Body() dto: CreateConvertDto) {
    return this.service.create(callerOf(req), dto);
  }

  @Patch(':id')
  @ApiOperation({
    summary:
      'Edit an own-unit convert (Admin: any). Moving stage logs history.',
  })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateConvertDto,
  ) {
    return this.service.update(callerOf(req), id, dto);
  }

  @Post(':id/promote')
  @ApiOperation({
    summary: "Promote a 'Planted in Parish' convert into the member register",
  })
  promote(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: PromoteConvertDto,
  ) {
    return this.service.promote(callerOf(req), id, dto);
  }
}

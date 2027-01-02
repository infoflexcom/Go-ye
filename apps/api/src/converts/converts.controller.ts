import {
  Body,
  Controller,
  Get,
  HttpCode,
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
  ApiOperation,
  ApiOkResponse,
  ApiCreatedResponse,
  ApiTags,
} from '@nestjs/swagger';
import { Roles, RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { ConvertsService } from './converts.service';
import {
  ConvertModel,
  ConvertPageModel,
  PromotionResultModel,
  StageHistoryModel,
  SyncBatchResultModel,
} from '../common/api-models';
import {
  AssignFollowupDto,
  BatchConvertsDto,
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
  @ApiOkResponse({ type: ConvertPageModel })
  list(
    @Req() req: AuthedRequest,
    @Query() query: ListConvertsQuery,
  ): Promise<ConvertPageModel> {
    return this.service.list(callerOf(req), query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One convert' })
  @ApiOkResponse({ type: ConvertModel })
  get(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<ConvertModel> {
    return this.service.get(callerOf(req), id);
  }

  @Get(':id/history')
  @ApiOperation({ summary: 'Stage pipeline history' })
  @ApiOkResponse({ type: [StageHistoryModel] })
  history(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<StageHistoryModel[]> {
    return this.service.history(callerOf(req), id);
  }

  @Get(':id/audit')
  @Roles('ADMIN')
  @ApiOperation({
    summary:
      'Audit trail of edits and reassignments (Admin only; phones masked to the last 3 digits)',
  })
  audit(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.auditTrail(callerOf(req), id);
  }

  @Post()
  @ApiOperation({
    summary:
      'Register a convert. Any level may create in ITS OWN unit; outside scope = 403.',
  })
  @ApiCreatedResponse({ type: ConvertModel })
  create(
    @Req() req: AuthedRequest,
    @Body() dto: CreateConvertDto,
  ): Promise<ConvertModel> {
    return this.service.create(callerOf(req), dto);
  }

  @Post('batch')
  @ApiOperation({
    summary:
      'Store up to 200 offline converts in one transaction (Phase 4.2). Each ' +
      'row reports its own outcome; replaying a batch is idempotent.',
  })
  @ApiCreatedResponse({ type: SyncBatchResultModel })
  batch(
    @Req() req: AuthedRequest,
    @Body() dto: BatchConvertsDto,
  ): Promise<SyncBatchResultModel> {
    return this.service.createBatch(callerOf(req), dto.records);
  }

  @Patch(':id')
  @ApiOperation({
    summary:
      'Edit an own-unit convert (Admin: any). Moving stage logs history.',
  })
  @ApiOkResponse({ type: ConvertModel })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateConvertDto,
  ): Promise<ConvertModel> {
    return this.service.update(callerOf(req), id, dto);
  }

  @Post(':id/assign-followup')
  @HttpCode(200)
  @ApiOperation({
    summary:
      'Assign a person in my subtree to follow this decision up. Any leader may do it for a decision below them; they do not gain edit rights over it.',
  })
  @ApiOkResponse({ type: ConvertModel })
  assignFollowup(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: AssignFollowupDto,
  ): Promise<ConvertModel> {
    return this.service.assignFollowup(callerOf(req), id, dto.userId);
  }

  @Post(':id/promote')
  @ApiOperation({
    summary: "Promote a 'Planted in Parish' convert into the member register",
  })
  @ApiCreatedResponse({ type: PromotionResultModel })
  promote(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: PromoteConvertDto,
  ): Promise<PromotionResultModel> {
    return this.service.promote(callerOf(req), id, dto);
  }
}

import {
  Body,
  Controller,
  Get,
  HttpCode,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
  Req,
  UseGuards,
} from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import {
  IsIn,
  IsOptional,
  IsString,
  MaxLength,
  MinLength,
} from 'class-validator';
import { RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import {
  FollowupAssigneeModel,
  FollowupSummaryModel,
  FollowupTaskModel,
} from '../common/api-models';
import { FollowupService } from './followup.service';

class ListTasksQuery {
  @ApiPropertyOptional({ enum: ['today', 'overdue', 'all'], default: 'today' })
  @IsOptional()
  @IsIn(['today', 'overdue', 'all'])
  scope?: 'today' | 'overdue' | 'all';

  @ApiPropertyOptional({ enum: ['me', 'any'], default: 'any' })
  @IsOptional()
  @IsIn(['me', 'any'])
  assignee?: 'me' | 'any';
}

export class CompleteTaskDto {
  @ApiProperty({ example: 'Called; she will come on Sunday.' })
  @IsString()
  @MinLength(2)
  @MaxLength(1000)
  outcome: string;
}

export class EscalateDto {
  @ApiPropertyOptional({
    description:
      'Simulated clock for tests and the "what will happen" preview. Defaults to now.',
    example: '2026-12-15T00:00:00.000Z',
  })
  @IsOptional()
  @IsString()
  asOf?: string;
}

@ApiTags('followup')
@ApiBearerAuth()
@Controller('followup')
@UseGuards(RolesGuard)
export class FollowupController {
  constructor(private readonly service: FollowupService) {}

  @Get('tasks')
  @ApiOperation({ summary: "Today's tasks (or overdue / all) in my scope" })
  @ApiOkResponse({ type: [FollowupTaskModel] })
  tasks(
    @Req() req: AuthedRequest,
    @Query() query: ListTasksQuery,
  ): Promise<FollowupTaskModel[]> {
    return this.service.list(callerOf(req), query);
  }

  @Get('summary')
  @ApiOperation({
    summary: 'Due today, overdue, done this week, completion rate',
  })
  @ApiOkResponse({ type: FollowupSummaryModel })
  summary(@Req() req: AuthedRequest): Promise<FollowupSummaryModel> {
    return this.service.summary(callerOf(req));
  }

  @Get('assignees')
  @ApiOperation({
    summary:
      'People in my scope I may assign to follow a New Decision up (my own subtree; Admin: anyone)',
  })
  @ApiOkResponse({ type: [FollowupAssigneeModel] })
  assignees(@Req() req: AuthedRequest): Promise<FollowupAssigneeModel[]> {
    return this.service.assignees(callerOf(req));
  }

  @Post('tasks/:id/complete')
  @HttpCode(200)
  @ApiOperation({ summary: 'Mark a reminder DONE with an outcome note' })
  @ApiOkResponse({ type: FollowupTaskModel })
  complete(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: CompleteTaskDto,
  ): Promise<FollowupTaskModel> {
    return this.service.complete(callerOf(req), id, dto.outcome);
  }

  @Post('escalate')
  @HttpCode(200)
  @ApiOperation({
    summary:
      "Escalate overdue tasks one step for the caller's visible tasks (worker > pastor > area leader). Each call moves a task one step, so it is not idempotent. The scheduled hourly job is the automatic path and allows one step per 24 h. Accepts a simulated clock.",
  })
  @ApiOkResponse({
    schema: {
      type: 'object',
      properties: {
        escalated: { type: 'integer', example: 2 },
        asOf: { type: 'string', example: '2026-12-15T00:00:00.000Z' },
      },
    },
  })
  async escalate(
    @Req() req: AuthedRequest,
    @Body() dto: EscalateDto,
  ): Promise<{ escalated: number; asOf: string }> {
    const asOf = dto.asOf ? new Date(dto.asOf) : new Date();
    const moved = await this.service.escalateOverdue(callerOf(req), asOf);
    return { escalated: moved.length, asOf: asOf.toISOString() };
  }
}

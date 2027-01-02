import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  HttpCode,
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
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import {
  IsIn,
  IsInt,
  IsOptional,
  IsString,
  Max,
  MaxLength,
  Min,
  MinLength,
} from 'class-validator';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { Roles, RolesGuard } from '../auth/guards';
import { JwtAuthGuard } from '../auth/guards';
import {
  FeatureRequestModel,
  FeedbackInboxModel,
  FeedbackModel,
} from '../common/api-models';
import {
  FEATURE_STATUSES,
  FEEDBACK_CATEGORIES,
  FEEDBACK_STATUSES,
  FeedbackService,
  MAX_BODY,
  MAX_TITLE,
  MIN_TITLE,
} from './feedback.service';

/**
 * A message a user sends from inside the app.
 *
 * Every field carries an `@ApiProperty` decorator as well as a validator, for
 * the reason found in 8.1: without the decorator Nest's Swagger module drops the
 * property from the spec, and the generated Dart client then offers a method
 * whose body cannot be built.
 */
class CreateFeedbackDto {
  @ApiProperty({
    enum: FEEDBACK_CATEGORIES,
    example: 'bug',
    description: 'What kind of message this is.',
  })
  @IsIn(FEEDBACK_CATEGORIES as unknown as string[])
  category!: string;

  @ApiProperty({
    example: 'The follow-up list shows a blank name for one convert.',
    description: 'The message. Required, at most 4000 characters.',
  })
  @IsString()
  @MinLength(1)
  @MaxLength(MAX_BODY)
  body!: string;

  @ApiPropertyOptional({
    example: '/followup',
    description: 'The screen the user was on, so the report can be placed.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(120)
  screen?: string;

  @ApiPropertyOptional({
    example: '0.8.0',
    description: 'The app release that sent this, from its own version.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(40)
  appVersion?: string;
}

class UpdateFeedbackDto {
  @ApiPropertyOptional({ enum: FEEDBACK_STATUSES, example: 'answered' })
  @IsOptional()
  @IsIn(FEEDBACK_STATUSES as unknown as string[])
  status?: string;

  @ApiPropertyOptional({
    example: 'Fixed in 0.8.1 — the name is now refreshed on retry.',
    description: 'What Admin did, shown back to the sender.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  adminNote?: string;
}

class InboxQuery {
  @ApiPropertyOptional({
    enum: FEEDBACK_STATUSES,
    description:
      'Narrow to one state. Omit for the whole inbox, unhandled first.',
  })
  @IsOptional()
  @IsIn(FEEDBACK_STATUSES as unknown as string[])
  status?: string;

  @ApiPropertyOptional({
    example: 50,
    description: 'Page size, 1–200. Default 50.',
  })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(200)
  limit?: number;

  @ApiPropertyOptional({ example: 0, description: 'Rows to skip. Default 0.' })
  @IsOptional()
  @IsInt()
  @Min(0)
  offset?: number;
}

class CreateFeatureDto {
  @ApiProperty({
    example: 'Offline mode for the soul-winner form',
    description: `The idea in one line. ${MIN_TITLE}–${MAX_TITLE} characters.`,
  })
  @IsString()
  @MinLength(MIN_TITLE)
  @MaxLength(MAX_TITLE)
  title!: string;

  @ApiPropertyOptional({
    example: 'Our area has no network on Sundays.',
    description: 'Why it matters. Optional.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(MAX_BODY)
  detail?: string;
}

class UpdateFeatureDto {
  @ApiPropertyOptional({ enum: FEATURE_STATUSES, example: 'shipped' })
  @IsOptional()
  @IsIn(FEATURE_STATUSES as unknown as string[])
  status?: string;

  @ApiPropertyOptional({
    example: '0.9.0',
    description:
      'The release an idea went out in. Required when status is shipped.',
  })
  @IsOptional()
  @IsString()
  @MaxLength(40)
  shippedIn?: string;

  @ApiPropertyOptional({ description: 'Admin’s note, shown in the log.' })
  @IsOptional()
  @IsString()
  @MaxLength(4000)
  adminNote?: string;
}

class FeatureQuery {
  @ApiPropertyOptional({
    enum: FEATURE_STATUSES,
    description: 'Narrow the log to one state.',
  })
  @IsOptional()
  @IsIn(FEATURE_STATUSES as unknown as string[])
  status?: string;
}

/**
 * Feedback (8.3) and the feature-request log.
 *
 * Read and write are deliberately asymmetric: **every** signed-in user may send
 * feedback and may see the feature log, because an idea nobody can see gathers no
 * support, while the *inbox* — everything everyone has sent — is Admin's. The
 * split is enforced in the database (021's policies), not only here, so a route
 * added later cannot accidentally widen it.
 */
@ApiTags('feedback')
@ApiBearerAuth()
@Controller('feedback')
@UseGuards(JwtAuthGuard, RolesGuard)
export class FeedbackController {
  constructor(private readonly feedback: FeedbackService) {}

  @Post()
  @ApiOperation({ summary: 'Send feedback. Any signed-in user.' })
  @ApiCreatedResponse({
    type: FeedbackModel,
    description: 'The stored message.',
  })
  async create(@Req() req: AuthedRequest, @Body() dto: CreateFeedbackDto) {
    return this.feedback.create(callerOf(req), {
      category: dto.category as never,
      body: dto.body,
      screen: dto.screen,
      appVersion: dto.appVersion,
    });
  }

  @Get('mine')
  @ApiOperation({
    summary: 'Your own feedback, newest first, with Admin’s replies.',
  })
  @ApiOkResponse({ type: [FeedbackModel], description: 'Up to 200 messages.' })
  async mine(@Req() req: AuthedRequest) {
    return this.feedback.mine(callerOf(req));
  }

  @Get('inbox')
  @Roles('Admin')
  @ApiOperation({
    summary: 'Admin: everything users have sent, unhandled first.',
  })
  @ApiOkResponse({
    type: FeedbackInboxModel,
    description: 'A page plus counts per status.',
  })
  async inbox(@Req() req: AuthedRequest, @Query() q: InboxQuery) {
    return this.feedback.inbox(callerOf(req), {
      status: q.status as never,
      limit: q.limit,
      offset: q.offset,
    });
  }

  @Patch(':id')
  @Roles('Admin')
  @ApiOperation({
    summary: 'Admin: record the status and the reply to a message.',
  })
  @ApiOkResponse({ type: FeedbackModel, description: 'The updated message.' })
  async update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateFeedbackDto,
  ) {
    return this.feedback.update(callerOf(req), id, {
      status: dto.status as never,
      adminNote: dto.adminNote,
    });
  }
}

/**
 * The feature-request log.
 *
 * A separate controller because it is a separate thing: ideas are grouped and
 * voted on, messages are answered. Sharing a controller would have meant a
 * shared tag and a reader who cannot tell which list is which.
 */
@ApiTags('features')
@ApiBearerAuth()
@Controller('feature-requests')
@UseGuards(JwtAuthGuard, RolesGuard)
export class FeatureRequestController {
  constructor(private readonly feedback: FeedbackService) {}

  @Get()
  @ApiOperation({
    summary: 'The feature-request log, most-wanted first. Any user.',
  })
  @ApiOkResponse({
    type: [FeatureRequestModel],
    description: 'Up to 200 ideas, with your own vote marked.',
  })
  async list(@Req() req: AuthedRequest, @Query() q: FeatureQuery) {
    return this.feedback.features(callerOf(req), q.status as never);
  }

  @Post()
  @ApiOperation({ summary: 'Propose an idea.' })
  @ApiCreatedResponse({
    type: FeatureRequestModel,
    description: 'The stored idea, already carrying your vote.',
  })
  async create(@Req() req: AuthedRequest, @Body() dto: CreateFeatureDto) {
    return this.feedback.createFeature(callerOf(req), {
      title: dto.title,
      detail: dto.detail,
    });
  }

  @Post(':id/vote')
  // Voting is idempotent: it returns the idea's new state, it does not create a
  // resource at a new location. Nest defaults a POST to 201, so the spec carried
  // both 200 and 201 for one route — which a generated client cannot reconcile
  // and a test cannot assert against.
  @HttpCode(200)
  @ApiOperation({
    summary: 'Vote for an idea. Idempotent — a second tap changes nothing.',
  })
  @ApiOkResponse({
    type: FeatureRequestModel,
    description: 'The idea with the recomputed count.',
  })
  async vote(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.feedback.vote(callerOf(req), id, 'add');
  }

  @Delete(':id/vote')
  @ApiOperation({ summary: 'Withdraw your vote. Idempotent.' })
  @ApiOkResponse({
    type: FeatureRequestModel,
    description: 'The idea with the recomputed count.',
  })
  async unvote(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.feedback.vote(callerOf(req), id, 'remove');
  }

  @Patch(':id')
  @Roles('Admin')
  @ApiOperation({
    summary: 'Admin: decide on an idea, and name the release when it ships.',
  })
  @ApiOkResponse({
    type: FeatureRequestModel,
    description: 'The updated idea.',
  })
  async update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateFeatureDto,
  ) {
    if (dto.status === 'shipped' && !dto.shippedIn) {
      throw new BadRequestException({
        code: 'validation_failed',
        message: 'One or more fields are invalid.',
        fields: { shippedIn: 'required_when_shipped' },
      });
    }
    return this.feedback.updateFeature(callerOf(req), id, {
      status: dto.status as never,
      shippedIn: dto.shippedIn,
      adminNote: dto.adminNote,
    });
  }
}

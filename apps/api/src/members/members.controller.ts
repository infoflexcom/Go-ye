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
import { RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { MemberModel, MemberPageModel } from '../common/api-models';
import { MembersService } from './members.service';
import {
  CreateMemberDto,
  ListMembersQuery,
  UpdateMemberDto,
} from './members.dto';

@ApiTags('members')
@ApiBearerAuth()
@Controller('members')
@UseGuards(RolesGuard)
export class MembersController {
  constructor(private readonly service: MembersService) {}

  @Get()
  @ApiOperation({ summary: 'Member register for your subtree' })
  @ApiOkResponse({ type: MemberPageModel })
  list(
    @Req() req: AuthedRequest,
    @Query() query: ListMembersQuery,
  ): Promise<MemberPageModel> {
    return this.service.list(callerOf(req), query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One member' })
  @ApiOkResponse({ type: MemberModel })
  get(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<MemberModel> {
    return this.service.get(callerOf(req), id);
  }

  @Post()
  @ApiOperation({
    summary:
      'Add a member to your own unit. Duplicate phone returns a warning, not an error.',
  })
  @ApiCreatedResponse({ type: MemberModel })
  create(
    @Req() req: AuthedRequest,
    @Body() dto: CreateMemberDto,
  ): Promise<MemberModel> {
    return this.service.create(callerOf(req), dto);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Edit an own-unit member' })
  @ApiOkResponse({ type: MemberModel })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateMemberDto,
  ): Promise<MemberModel> {
    return this.service.update(callerOf(req), id, dto);
  }
}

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
  list(@Req() req: AuthedRequest, @Query() query: ListMembersQuery) {
    return this.service.list(callerOf(req), query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One member' })
  get(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.get(callerOf(req), id);
  }

  @Post()
  @ApiOperation({
    summary:
      'Add a member to your own unit. Duplicate phone returns a warning, not an error.',
  })
  create(@Req() req: AuthedRequest, @Body() dto: CreateMemberDto) {
    return this.service.create(callerOf(req), dto);
  }

  @Patch(':id')
  @ApiOperation({ summary: 'Edit an own-unit member' })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateMemberDto,
  ) {
    return this.service.update(callerOf(req), id, dto);
  }
}

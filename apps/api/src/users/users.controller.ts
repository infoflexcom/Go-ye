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
import { Roles, RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { CreateUserDto, ListUsersQuery, UpdateUserDto } from './users.dto';
import { UsersService } from './users.service';

@ApiTags('users')
@ApiBearerAuth()
@Controller('users')
@UseGuards(RolesGuard)
export class UsersController {
  constructor(private readonly service: UsersService) {}

  @Get('me')
  @ApiOperation({ summary: 'My own profile (role, unit, language)' })
  me(@Req() req: AuthedRequest) {
    return callerOf(req);
  }

  @Get()
  @Roles('ADMIN')
  @ApiOperation({
    summary: 'List users (Admin). RLS limits leaders to their own subtree.',
  })
  list(@Req() req: AuthedRequest, @Query() query: ListUsersQuery) {
    return this.service.list(callerOf(req), query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One user in your scope' })
  get(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.get(callerOf(req), id);
  }

  @Post()
  @Roles('ADMIN')
  @ApiOperation({ summary: 'Create a user (Admin)' })
  create(@Req() req: AuthedRequest, @Body() dto: CreateUserDto) {
    return this.service.create(callerOf(req), dto);
  }

  @Patch(':id')
  @Roles('ADMIN')
  @ApiOperation({
    summary: 'Update a user, deactivate, or reset password (Admin)',
  })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateUserDto,
  ) {
    return this.service.update(callerOf(req), id, dto);
  }
}

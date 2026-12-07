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
import { Roles, RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { CallerModel, UserModel } from '../common/api-models';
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
  @ApiOkResponse({ type: CallerModel })
  me(@Req() req: AuthedRequest): CallerModel {
    return callerOf(req);
  }

  @Get()
  @Roles('ADMIN')
  @ApiOperation({
    summary: 'List users (Admin). RLS limits leaders to their own subtree.',
  })
  @ApiOkResponse({ type: [UserModel] })
  list(
    @Req() req: AuthedRequest,
    @Query() query: ListUsersQuery,
  ): Promise<UserModel[]> {
    return this.service.list(callerOf(req), query);
  }

  @Get(':id')
  @ApiOperation({ summary: 'One user in your scope' })
  @ApiOkResponse({ type: UserModel })
  get(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
  ): Promise<UserModel> {
    return this.service.get(callerOf(req), id);
  }

  @Post()
  @ApiOperation({
    summary:
      'Create a user: Admin anywhere, or a leader inside the subtree they lead (3.1 hands a new unit to its leader)',
  })
  @ApiCreatedResponse({ type: UserModel })
  create(
    @Req() req: AuthedRequest,
    @Body() dto: CreateUserDto,
  ): Promise<UserModel> {
    return this.service.create(callerOf(req), dto);
  }

  @Patch(':id')
  @ApiOperation({
    summary:
      'Update a user, deactivate, or reset password (Admin, or the leader of the subtree the user belongs to)',
  })
  @ApiOkResponse({ type: UserModel })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateUserDto,
  ): Promise<UserModel> {
    return this.service.update(callerOf(req), id, dto);
  }
}

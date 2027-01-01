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
  Res,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { IsOptional, IsUUID } from 'class-validator';
import {
  ApiBearerAuth,
  ApiBody,
  ApiConsumes,
  ApiCreatedResponse,
  ApiOkResponse,
  ApiOperation,
  ApiProduces,
  ApiProperty,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { Response } from 'express';
import { Roles, RolesGuard } from '../auth/guards';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { MemberModel, MemberPageModel } from '../common/api-models';
import { MembersService } from './members.service';
import {
  CreateMemberDto,
  ListMembersQuery,
  UpdateMemberDto,
} from './members.dto';

class ImportMembersQuery {
  @ApiPropertyOptional({
    description:
      'Restrict an export to one unit (default: everything I can see)',
    format: 'uuid',
  })
  @IsOptional()
  @IsUUID()
  unitId?: string;
}

class ImportMembersResultModel {
  @ApiProperty({ type: 'integer', example: 42 })
  created: number;

  @ApiProperty({
    type: 'integer',
    example: 3,
    description: 'Rows whose phone already existed',
  })
  duplicates: number;

  @ApiProperty({
    type: 'array',
    items: { type: 'object', additionalProperties: true },
  })
  rows: Array<Record<string, unknown>>;

  @ApiProperty({
    type: 'array',
    items: { type: 'object', additionalProperties: true },
  })
  errors: Array<Record<string, unknown>>;
}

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

  @Get(':id/audit')
  @Roles('ADMIN')
  @ApiOperation({
    summary:
      'Audit trail of member edits (Admin only; phones masked to the last 3 digits)',
  })
  audit(@Req() req: AuthedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.service.auditTrail(callerOf(req), id);
  }

  @Patch(':id')
  @ApiOperation({
    summary:
      'Edit a member in your subtree (leaders: own unit and everything below; Admin: any)',
  })
  @ApiOkResponse({ type: MemberModel })
  update(
    @Req() req: AuthedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdateMemberDto,
  ): Promise<MemberModel> {
    return this.service.update(callerOf(req), id, dto);
  }

  @Get('export/csv')
  @ApiOperation({ summary: 'Export my visible member register as CSV' })
  @ApiProduces('text/csv')
  async exportCsv(
    @Req() req: AuthedRequest,
    @Query() query: ImportMembersQuery,
    @Res() res: Response,
  ): Promise<void> {
    const csv = await this.service.exportCsv(callerOf(req), query.unitId);
    res
      .status(200)
      .setHeader('content-type', 'text/csv; charset=utf-8')
      .setHeader(
        'content-disposition',
        `attachment; filename="goye-members-${new Date().toISOString().slice(0, 10)}.csv"`,
      )
      .send(csv);
  }

  @Post('import')
  @HttpCode(200)
  @UseInterceptors(FileInterceptor('file'))
  // Multipart for browsers/apps that upload a file, plus the JSON form the
  // Windows and mobile clients use (`{csv: "..."}`) — one transport everywhere.
  @ApiConsumes('application/json', 'multipart/form-data', 'text/csv')
  @ApiOperation({
    summary:
      'Import members from a CSV (Excel: "Save as CSV"). Rows are validated individually; duplicate phones are warnings.',
  })
  @ApiBody({
    schema: {
      type: 'object',
      properties: {
        file: { type: 'string', format: 'binary' },
        csv: {
          type: 'string',
          description:
            'Raw CSV text, for clients that post JSON instead of a file upload',
        },
      },
    },
  })
  @ApiOkResponse({ type: ImportMembersResultModel })
  async importMembers(
    @Req() req: AuthedRequest,
    @UploadedFile() file: { buffer: Buffer } | undefined,
    @Body('csv') csvBody?: string,
  ): Promise<ImportMembersResultModel> {
    // Accept a multipart upload (the app) or a raw CSV string (curl/scripts).
    const text = file?.buffer ? file.buffer.toString('utf8') : (csvBody ?? '');
    return this.service.importCsv(callerOf(req), text);
  }
}

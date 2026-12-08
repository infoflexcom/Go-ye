import { Controller, Get, Query, Req, UseGuards } from '@nestjs/common';
import {
  ApiBearerAuth,
  ApiOkResponse,
  ApiOperation,
  ApiPropertyOptional,
  ApiTags,
} from '@nestjs/swagger';
import { IsIn, IsInt, IsOptional, Max, Min } from 'class-validator';
import { AuthedRequest, callerOf } from '../auth/authed-request';
import { RolesGuard } from '../auth/guards';
import { SyncConflictModel, SyncStatusModel } from '../common/api-models';
import { ConflictsService, ConflictEntity } from '../common/conflicts.service';
import { DbService } from '../db/db.service';

export class ListConflictsQuery {
  @ApiPropertyOptional({ enum: ['converts', 'members'] })
  @IsOptional()
  @IsIn(['converts', 'members'])
  entity?: ConflictEntity;

  @ApiPropertyOptional({ type: 'integer', default: 50, maximum: 200 })
  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(200)
  limit?: number;
}

/**
 * Phase 4.2 — what a device needs to describe its own sync state, and the audit
 * of edits that overwrote a newer row.
 *
 * `/sync/status` is deliberately public-shaped but authenticated: it reports the
 * server's clock (a phone with a wrong clock queues edits with impossible
 * timestamps, and the client compares), the largest page it will serve (so a
 * large-batch sync can plan), and how many conflicts sit in the caller's subtree.
 */
@ApiTags('sync')
@ApiBearerAuth()
@Controller('sync')
@UseGuards(RolesGuard)
export class SyncController {
  constructor(
    private readonly db: DbService,
    private readonly conflicts: ConflictsService,
  ) {}

  @Get('status')
  @ApiOperation({
    summary: 'Reachability, server clock, batch size and open conflict count',
  })
  @ApiOkResponse({ type: SyncStatusModel })
  async status(@Req() req: AuthedRequest): Promise<SyncStatusModel> {
    const user = callerOf(req);
    const rows = await this.db.asUser(user.id, (c) =>
      c
        .query<{ n: number }>(
          `SELECT count(*)::int AS n
             FROM sync_conflicts
            WHERE created_at > now() - interval '30 days'`,
        )
        .then((r) => r.rows),
    );
    return {
      reachable: true,
      serverTime: new Date().toISOString(),
      openConflicts: rows[0]?.n ?? 0,
      maxBatch: 200,
      contractVersion: 'v1',
    };
  }

  @Get('conflicts')
  @ApiOperation({
    summary: 'Edits that overwrote a newer row, newest first (RLS-scoped)',
  })
  @ApiOkResponse({ type: [SyncConflictModel] })
  async list(
    @Req() req: AuthedRequest,
    @Query() query: ListConflictsQuery,
  ): Promise<SyncConflictModel[]> {
    const user = callerOf(req);
    return this.db.asUser(user.id, (c) =>
      this.conflicts.list(
        (sql, params) => c.query(sql, params).then((r) => r.rows),
        query.entity,
        query.limit ?? 50,
      ),
    ) as Promise<SyncConflictModel[]>;
  }
}

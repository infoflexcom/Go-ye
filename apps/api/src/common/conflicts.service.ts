import { Injectable, Logger } from '@nestjs/common';
import { PoolClient } from 'pg';
import { RequestUser } from '../db/db.service';

export type ConflictEntity = 'converts' | 'members';

/** One field that differed between the device's base and the server's row. */
export interface FieldConflict {
  device: unknown;
  server: unknown;
}

/**
 * Records edits that overwrote a newer server row (Phase 4.2).
 *
 * The product decision (Master Spec: offline-first, "conflict resolution:
 * last-write-wins with audit for edits") is that the arriving write wins, because
 * refusing it would strand the record on one phone. What is NOT allowed is losing
 * the fact that something changed underneath: this service writes the losing
 * values to `sync_conflicts` in the same transaction as the update, so the audit
 * and the data can never disagree.
 */
@Injectable()
export class ConflictsService {
  private readonly logger = new Logger(ConflictsService.name);

  /**
   * Compares the device's base row with the server's current row and, when the
   * server is ahead, records the differing fields.
   *
   * Runs on the caller's transaction so a rolled-back update leaves no ghost
   * conflict. Never throws for a logging failure: an audit row must not fail the
   * user's save (the same trade-off `audit_logs` makes).
   */
  async recordIfStale(
    client: PoolClient,
    params: {
      entity: ConflictEntity;
      entityId: string;
      orgUnitId: string;
      user: RequestUser;
      /** Version the device based its edit on; undefined when it did not say. */
      baseVersion?: number;
      /** The row as it was before this UPDATE. */
      current: Record<string, unknown> & { version: number };
      /** The fields the device sent, by API name. */
      incoming: Record<string, unknown>;
      clientUuid?: string;
    },
  ): Promise<boolean> {
    const { baseVersion, current } = params;
    if (baseVersion === undefined || baseVersion === null) {
      // No claim about the base version: nothing to contradict. Counted as no
      // conflict because inventing one would make every old client noisy.
      return false;
    }
    if (current.version <= baseVersion) return false;

    const fields: Record<string, FieldConflict> = {};
    for (const [key, incomingValue] of Object.entries(params.incoming)) {
      if (incomingValue === undefined || incomingValue === null) continue;
      // Compare on the JSON form: pg hands back Date objects and numerics whose
      // `!==` against a string would report a difference that does not exist.
      const serverValue = current[key];
      const a = JSON.stringify(normalise(serverValue));
      const b = JSON.stringify(normalise(incomingValue));
      if (a !== b) fields[key] = { device: incomingValue, server: serverValue };
    }

    try {
      await client.query(
        `INSERT INTO sync_conflicts
           (entity, entity_id, client_version, server_version, fields,
            actor_user_id, client_uuid, org_unit_id)
         VALUES ($1,$2,$3,$4,$5::jsonb,$6,$7,$8)`,
        [
          params.entity,
          params.entityId,
          baseVersion,
          current.version,
          JSON.stringify(fields),
          params.user.id,
          params.clientUuid ?? null,
          params.orgUnitId,
        ],
      );
      // Loud enough to find in a log, quiet enough not to be an incident.
      this.logger.warn(
        `${params.entity} ${params.entityId} overwrote v${current.version} ` +
          `from a device on v${baseVersion} (${Object.keys(fields).length} field(s) differed)`,
      );
      return true;
    } catch (err) {
      this.logger.error(
        `could not record a ${params.entity} conflict: ${(err as Error).message}`,
      );
      return false;
    }
  }

  /** Conflicts visible to the caller (RLS: own subtree; Admin: all). */
  async list(
    query: (sql: string, params?: unknown[]) => Promise<unknown[]>,
    entity?: ConflictEntity,
    limit = 50,
  ): Promise<unknown[]> {
    return query(
      `SELECT id, entity, entity_id, client_version, server_version, fields,
              actor_user_id, created_at
         FROM sync_conflicts
        WHERE ($1::text IS NULL OR entity = $1::text)
        ORDER BY created_at DESC
        LIMIT $2::int`,
      [entity ?? null, Math.min(Math.max(limit, 1), 200)],
    );
  }
}

/** Dates to ISO strings so two spellings of the same instant compare equal. */
function normalise(value: unknown): unknown {
  if (value instanceof Date) return value.toISOString();
  if (typeof value === 'string' && /^\d{4}-\d{2}-\d{2}T/.test(value)) {
    const parsed = new Date(value);
    return Number.isNaN(parsed.getTime()) ? value : parsed.toISOString();
  }
  return value;
}

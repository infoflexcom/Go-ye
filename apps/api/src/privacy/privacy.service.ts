import {
  BadRequestException,
  Injectable,
  Optional,
  Logger,
  NotFoundException,
} from '@nestjs/common';
import { PoolClient } from 'pg';
import { AuditService } from '../common/audit.service';
import { DbService, RequestUser } from '../db/db.service';

/** The consent wording currently in force. Bump when the text changes. */
export const CONSENT_TEXT_VERSION = '2026-12-v1';
export const CONSENT_TEXT =
  'I agree that Go-Ye (RCCG Evangelism Directorate) may store my name, phone ' +
  'number and address to follow me up, and may contact me by phone, SMS or ' +
  'WhatsApp. I can ask for my data to be exported or removed at any time by ' +
  'asking any church worker or by using "Remove my data" in the app.';

export type PrivacyEntity = 'converts' | 'members';

/** One row of the retention policy, as the API publishes it. */
export interface RetentionPolicy {
  table_name: string;
  retain_days: number;
  only_inactive: boolean;
  rationale: string;
  updated_at: string;
}

export interface ConsentEntry {
  id: string;
  action: string;
  text_version: string;
  actor_user_id: string | null;
  created_at: string;
  note: string | null;
}

/** Everything held about one person, as one JSON document. */
export interface PersonExport {
  entity: PrivacyEntity;
  exportedAt: string;
  textVersion: string;
  person: Record<string, unknown>;
  consent: ConsentEntry[];
  stageHistory: unknown[];
  followupTasks: unknown[];
  followupLogs: unknown[];
  memberRecord: unknown | null;
  erasureRequests: unknown[];
}

/** Which columns an erasure must clear, per entity. */
const PII_FIELDS: Record<PrivacyEntity, string[]> = {
  converts: [
    'full_name',
    'phone',
    'address',
    'notes',
    'gender',
    'age_range',
    'assigned_parish_id',
    'assigned_followup_user_id',
    'client_uuid',
  ],
  members: [
    'full_name',
    'phone',
    'email',
    'address',
    'gender',
    'date_of_birth',
    'marital_status',
    'department',
    'client_uuid',
  ],
};

/**
 * Phase 4.3 — the data-subject side of the product.
 *
 * Three promises, each enforced here rather than by the UI:
 *  - every record shows the consent it was collected under, with its wording;
 *  - a person's data can be exported as one document (portability, NDPR art.
 *    2.13 / GDPR art. 20);
 *  - "remove my data" actually removes the identifying fields, immediately, and
 *    leaves an audit row of what was cleared (NDPR art. 2.13 / GDPR art. 17).
 *
 * Erasure anonymises instead of deleting: a DELETE would change every ancestor's
 * convert count and cascade away the follow-up history, so the church would lose
 * a record it is accountable for while the person lost nothing extra. The row
 * stays, the person does not.
 */
@Injectable()
export class PrivacyService {
  private readonly logger = new Logger(PrivacyService.name);

  constructor(
    private readonly db: DbService,
    @Optional() private readonly audit?: AuditService,
  ) {}

  /**
   * Audit the export in its own transaction: the export already committed, so a
   * row written with the same client would be lost if it rolled back later. The
   * disclosure happened either way, and that is what the trail must show.
   */
  private async auditExport(
    user: RequestUser,
    entity: PrivacyEntity,
    id: string,
  ): Promise<void> {
    await this.audit?.record({
      actorUserId: user.id,
      action: 'view_person_export',
      entity,
      entityId: id,
      details: { exportVersion: CONSENT_TEXT_VERSION },
    });
  }

  // ------------------------------------------------------------------ consent

  /** The consent the record currently stands on, plus its full history. */
  async consent(
    user: RequestUser,
    entity: PrivacyEntity,
    id: string,
  ): Promise<{
    entity: string;
    entityId: string;
    granted: boolean;
    timestamp: string | null;
    textVersion: string;
    text: string;
    history: ConsentEntry[];
  }> {
    return this.db.asUser(user.id, async (c) => {
      const row = await this.readConsentState(c, entity, id);
      if (!row) {
        throw new NotFoundException({
          code: 'not_found',
          message: 'That record is not in your scope, or does not exist.',
        });
      }
      const history = await c.query<ConsentEntry>(
        `SELECT id, action, text_version, actor_user_id, created_at, note
           FROM consent_events
          WHERE entity = $1 AND entity_id = $2
          ORDER BY created_at DESC`,
        [entity, id],
      );
      return {
        entity,
        entityId: id,
        granted: row.granted,
        timestamp: row.timestamp,
        textVersion: row.textVersion,
        text: CONSENT_TEXT,
        history: history.rows,
      };
    });
  }

  /**
   * Records a consent event and moves the record's own consent flag.
   *
   * Withdrawing consent on a convert is not a delete: the person asked to stop
   * being contacted, so the record is flagged inactive and the follow-up ladder
   * is cancelled. The erasure endpoint is the separate, stronger request.
   */
  async recordConsent(
    user: RequestUser,
    entity: PrivacyEntity,
    id: string,
    action: 'granted' | 'withdrawn' | 'reaffirmed',
    note?: string,
  ): Promise<{ ok: true; action: string; textVersion: string }> {
    return this.db.asUser(user.id, async (c) => {
      const state = await this.readConsentState(c, entity, id);
      if (!state) {
        throw new NotFoundException({
          code: 'not_found',
          message: 'That record is not in your scope, or does not exist.',
        });
      }
      await c.query(
        `INSERT INTO consent_events
           (entity, entity_id, action, text_version, actor_user_id, note)
         VALUES ($1,$2,$3,$4,$5,$6)`,
        [entity, id, action, CONSENT_TEXT_VERSION, user.id, note ?? null],
      );

      if (entity === 'converts') {
        // The converts table enforces consent_given = true (a stored convert
        // always had consent once). Withdrawal therefore moves the row out of the
        // active population instead of flipping a NOT NULL-true column.
        await c.query(
          action === 'withdrawn'
            ? `UPDATE converts SET status = 'inactive' WHERE id = $1`
            : `UPDATE converts SET status = 'active' WHERE id = $1 AND status = 'inactive'`,
          [id],
        );
        if (action === 'withdrawn') {
          await c.query(
            `UPDATE followup_tasks SET status = 'cancelled'
              WHERE convert_id = $1 AND status IN ('pending', 'overdue', 'escalated')`,
            [id],
          );
        }
      } else {
        await c.query(`UPDATE members SET is_active = $2 WHERE id = $1`, [
          id,
          action !== 'withdrawn',
        ]);
      }
      this.logger.log(
        `consent ${action} recorded for ${entity} ${id} (${CONSENT_TEXT_VERSION})`,
      );
      return { ok: true, action, textVersion: CONSENT_TEXT_VERSION };
    });
  }

  // ------------------------------------------------------------------- export

  /** One person's whole record, including everything derived from it. */
  async exportPerson(
    user: RequestUser,
    entity: PrivacyEntity,
    id: string,
  ): Promise<PersonExport> {
    const doc = await this.db.asUser(user.id, async (c) => {
      const person = await c.query<Record<string, unknown>>(
        entity === 'converts'
          ? 'SELECT * FROM converts WHERE id = $1'
          : 'SELECT * FROM members WHERE id = $1',
        [id],
      );
      if (!person.rows[0]) {
        throw new NotFoundException({
          code: 'not_found',
          message: 'That record is not in your scope, or does not exist.',
        });
      }

      const consent = await c.query<ConsentEntry>(
        `SELECT id, action, text_version, actor_user_id, created_at, note
           FROM consent_events WHERE entity = $1 AND entity_id = $2
          ORDER BY created_at`,
        [entity, id],
      );

      let stageHistory: unknown[] = [];
      let followupTasks: unknown[] = [];
      let followupLogs: unknown[] = [];
      let memberRecord: unknown | null = null;

      if (entity === 'converts') {
        stageHistory = (
          await c.query(
            `SELECT from_stage, to_stage, created_at FROM stage_history
              WHERE convert_id = $1 ORDER BY created_at`,
            [id],
          )
        ).rows;
        followupTasks = (
          await c.query(
            `SELECT kind, due_at, status, outcome, completed_at FROM followup_tasks
              WHERE convert_id = $1 ORDER BY due_at`,
            [id],
          )
        ).rows;
        followupLogs = (
          await c.query(
            `SELECT outcome, notes, created_at FROM followup_logs
              WHERE convert_id = $1 ORDER BY created_at`,
            [id],
          )
        ).rows;
        memberRecord =
          (
            await c.query(
              `SELECT id, full_name, phone, email, date_joined, org_unit_id
                 FROM members WHERE promoted_from_convert_id = $1`,
              [id],
            )
          ).rows[0] ?? null;
      }

      const erasures = await c.query(
        `SELECT status, method, created_at, completed_at FROM erasure_requests
          WHERE entity = $1 AND entity_id = $2 ORDER BY created_at`,
        [entity, id],
      );

      return {
        entity,
        exportedAt: new Date().toISOString(),
        textVersion: CONSENT_TEXT_VERSION,
        person: person.rows[0],
        consent: consent.rows,
        stageHistory,
        followupTasks,
        followupLogs,
        memberRecord,
        erasureRequests: erasures.rows,
      };
    });
    await this.auditExport(user, entity, id);
    return doc;
  }

  // ------------------------------------------------------------------ erasure

  /**
   * "Remove my data": clears every identifying field, keeps the row and the
   * counts, and records what was cleared.
   *
   * Runs as the caller, so RLS decides whether they may touch the record at all
   * (a sibling parish gets a 404 before any write).
   */
  async erase(
    user: RequestUser,
    entity: PrivacyEntity,
    id: string,
    reason?: string,
  ): Promise<{
    ok: true;
    requestId: string;
    method: string;
    clearedFields: string[];
  }> {
    return this.db.asUser(user.id, async (c) => {
      const found = await c.query<{ id: string; org_unit_id: string }>(
        entity === 'converts'
          ? 'SELECT id, owner_org_unit_id AS org_unit_id FROM converts WHERE id = $1'
          : 'SELECT id, org_unit_id FROM members WHERE id = $1',
        [id],
      );
      const record = found.rows[0];
      if (!record) {
        throw new NotFoundException({
          code: 'not_found',
          message: 'That record is not in your scope, or does not exist.',
        });
      }
      const already = await c.query(
        `SELECT 1 FROM erasure_requests
          WHERE entity = $1 AND entity_id = $2 AND status = 'completed'`,
        [entity, id],
      );
      if (already.rows[0]) {
        throw new BadRequestException({
          code: 'already_removed',
          message: "This person's data has already been removed.",
        });
      }

      const cleared = PII_FIELDS[entity];
      if (entity === 'converts') {
        // Every identifying column becomes a stable marker rather than NULL where
        // the schema requires a value (full_name is NOT NULL).
        await c.query(
          `UPDATE converts SET
             full_name = 'Removed at owner''s request',
             phone = NULL,
             address = NULL,
             notes = NULL,
             gender = NULL,
             age_range = NULL,
             assigned_parish_id = NULL,
             assigned_followup_user_id = NULL,
             client_uuid = NULL,
             status = 'removed'
           WHERE id = $1`,
          [id],
        );
        // Follow-up content mentions the person: clear the free text, keep the
        // task rows so the ladder's completion history stays countable.
        await c.query(
          `UPDATE followup_logs SET notes = NULL WHERE convert_id = $1`,
          [id],
        );
        await c.query(
          `UPDATE followup_tasks
              SET status = 'cancelled', outcome = NULL
            WHERE convert_id = $1 AND status IN ('pending', 'overdue', 'escalated')`,
          [id],
        );
      } else {
        await c.query(
          `UPDATE members SET
             full_name = 'Removed at owner''s request',
             phone = NULL,
             email = NULL,
             address = NULL,
             gender = NULL,
             date_of_birth = NULL,
             marital_status = NULL,
             department = NULL,
             client_uuid = NULL,
             is_active = false
           WHERE id = $1`,
          [id],
        );
      }

      const request = await c.query<{ id: string }>(
        `INSERT INTO erasure_requests
           (entity, entity_id, requested_by, reason, status, method,
            completed_at, completed_by, cleared_fields, org_unit_id)
         VALUES ($1,$2,$3,$4,'completed','anonymised',now(),$3,$5::jsonb,$6)
         RETURNING id`,
        [
          entity,
          id,
          user.id,
          reason ?? null,
          JSON.stringify(cleared),
          record.org_unit_id,
        ],
      );
      await c.query(
        `INSERT INTO consent_events (entity, entity_id, action, text_version, actor_user_id, note)
         VALUES ($1,$2,'withdrawn',$3,$4,'Data removed at the owner''s request')`,
        [entity, id, CONSENT_TEXT_VERSION, user.id],
      );
      this.logger.log(
        `erased ${entity} ${id}: ${cleared.length} field(s) cleared`,
      );
      return {
        ok: true,
        requestId: request.rows[0].id,
        method: 'anonymised',
        clearedFields: cleared,
      };
    });
  }

  // ---------------------------------------------------------------- retention

  /** The policy as data, so the app can show it and an auditor can read it. */
  async retentionPolicy(user: RequestUser): Promise<RetentionPolicy[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<RetentionPolicy>(
        `SELECT table_name, retain_days, only_inactive, rationale, updated_at
           FROM retention_policy ORDER BY table_name`,
      );
      return res.rows;
    });
  }

  /**
   * How many rows the next retention run WOULD remove, per table.
   *
   * Counting only, never deleting: a monthly human decision is the point (see
   * docs/COMPLIANCE.md). The counts are what the Admin sees before pressing
   * "run retention" on a database copy.
   */
  async retentionCandidates(
    user: RequestUser,
  ): Promise<Array<{ table: string; retainDays: number; candidates: number }>> {
    return this.db.asUser(user.id, async (c) => {
      const policy = await c.query<{
        table_name: string;
        retain_days: number;
        only_inactive: boolean;
      }>(`SELECT table_name, retain_days, only_inactive FROM retention_policy`);
      const out: Array<{
        table: string;
        retainDays: number;
        candidates: number;
      }> = [];
      for (const row of policy.rows) {
        // Table names come from our own policy table, never from a request; the
        // interval is parameterised.
        const sql = CANDIDATE_SQL[row.table_name];
        if (!sql) continue;
        try {
          const res = await c.query<{ n: number }>(sql, [row.retain_days]);
          out.push({
            table: row.table_name,
            retainDays: row.retain_days,
            candidates: res.rows[0]?.n ?? 0,
          });
        } catch {
          // A table the deployed schema does not have yet is reported as zero,
          // not an error: the policy is configuration, not a migration gate.
          out.push({
            table: row.table_name,
            retainDays: row.retain_days,
            candidates: 0,
          });
        }
      }
      return out;
    });
  }

  // ------------------------------------------------------------------ helpers

  private async readConsentState(
    c: PoolClient,
    entity: PrivacyEntity,
    id: string,
  ): Promise<{
    granted: boolean;
    timestamp: string | null;
    textVersion: string;
  } | null> {
    if (entity === 'converts') {
      const res = await c.query<{
        consent_given: boolean;
        consent_timestamp: string | null;
      }>(
        'SELECT consent_given, consent_timestamp FROM converts WHERE id = $1',
        [id],
      );
      const row = res.rows[0];
      if (!row) return null;
      return {
        granted: row.consent_given,
        timestamp: row.consent_timestamp,
        textVersion: CONSENT_TEXT_VERSION,
      };
    }
    const res = await c.query<{ is_active: boolean; created_at: string }>(
      'SELECT is_active, created_at FROM members WHERE id = $1',
      [id],
    );
    const row = res.rows[0];
    if (!row) return null;
    // The member register records consent by being a member; the event log is
    // the authority on withdrawals, which is why the row flag is only the summary.
    return {
      granted: row.is_active,
      timestamp: row.created_at,
      textVersion: CONSENT_TEXT_VERSION,
    };
  }
}

/** Per-table candidate counts. Kept as literals so nothing is interpolated. */
const CANDIDATE_SQL: Record<string, string> = {
  converts: `SELECT count(*)::int AS n FROM converts
              WHERE status <> 'active'
                AND updated_at < now() - ($1::int || ' days')::interval`,
  members: `SELECT count(*)::int AS n FROM members
             WHERE is_active = false
               AND updated_at < now() - ($1::int || ' days')::interval`,
  followup_logs: `SELECT count(*)::int AS n FROM followup_logs
                   WHERE created_at < now() - ($1::int || ' days')::interval`,
  tract_views: `SELECT count(*)::int AS n FROM tract_views
                 WHERE opened_at < now() - ($1::int || ' days')::interval`,
  otp_codes: `SELECT count(*)::int AS n FROM otp_codes
               WHERE created_at < now() - ($1::int || ' days')::interval`,
  refresh_tokens: `SELECT count(*)::int AS n FROM refresh_tokens
                    WHERE expires_at < now() - ($1::int || ' days')::interval`,
  audit_logs: `SELECT count(*)::int AS n FROM audit_logs
                WHERE created_at < now() - ($1::int || ' days')::interval`,
  convert_audit: `SELECT count(*)::int AS n FROM convert_audit
                   WHERE created_at < now() - ($1::int || ' days')::interval`,
  member_audit: `SELECT count(*)::int AS n FROM member_audit
                  WHERE created_at < now() - ($1::int || ' days')::interval`,
  sync_conflicts: `SELECT count(*)::int AS n FROM sync_conflicts
                    WHERE created_at < now() - ($1::int || ' days')::interval`,
  message_usage: `SELECT count(*)::int AS n FROM message_usage
                   WHERE updated_at < now() - ($1::int || ' days')::interval`,
};

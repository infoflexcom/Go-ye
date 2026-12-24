import { Injectable, Logger } from '@nestjs/common';
import { PoolClient } from 'pg';
import { DbService } from '../db/db.service';

/** The actions worth an audit row. A closed set, so nothing free-forms a string. */
export type AuditAction =
  | 'view_convert'
  | 'view_member'
  | 'view_person_export'
  | 'edit_convert'
  | 'edit_member'
  | 'erased_person'
  | 'consent_withdrawn'
  | 'login_succeeded'
  | 'login_failed'
  | 'login_locked'
  | 'otp_requested'
  | 'role_changed'
  | 'unit_moved'
  | 'admin_viewed_usage';

/**
 * Phase 4.4 — the audit trail of access to personal data.
 *
 * Design decision (D-30): a row is written for every read of one person's record
 * and for every write, but NOT for list endpoints. A list of 200 converts would
 * write 200 rows per screen, which turns the audit log into a second copy of the
 * personal data with worse protection; the meaningful question ("who opened THIS
 * person's record?") is answerable from the single-record path.
 *
 * Never throws: an audit write must not fail the user's request. A failure is
 * logged at error level and counted in `auditFailures` so a monitoring alert can
 * see it.
 */
@Injectable()
export class AuditService {
  private readonly logger = new Logger(AuditService.name);
  /** Monotonic count of failed audit writes, exposed for /health-style checks. */
  private failures = 0;

  constructor(private readonly db: DbService) {}

  get auditFailures(): number {
    return this.failures;
  }

  /** In-transaction write, for actions that must be atomic with the change. */
  async recordIn(
    client: PoolClient,
    params: {
      actorUserId: string | null;
      action: AuditAction;
      entity?: string;
      entityId?: string | null;
      details?: Record<string, unknown>;
    },
  ): Promise<void> {
    try {
      await client.query(
        `INSERT INTO audit_logs (actor_user_id, action, entity, entity_id, details)
         VALUES ($1,$2,$3,$4,$5::jsonb)`,
        [
          params.actorUserId,
          params.action,
          params.entity ?? null,
          params.entityId ?? null,
          JSON.stringify(params.details ?? {}),
        ],
      );
    } catch (err) {
      this.failures++;
      this.logger.error(`audit write failed: ${(err as Error).message}`);
    }
  }

  /**
   * Standalone write for reads. Runs on the privileged connection only when there
   * is no user context to borrow — a read audit happens AFTER the read, outside
   * its transaction, so using `asUser` would open a second transaction for a row
   * the user can already see.
   */
  async record(params: {
    actorUserId: string | null;
    action: AuditAction;
    entity?: string;
    entityId?: string | null;
    details?: Record<string, unknown>;
  }): Promise<void> {
    try {
      await this.db.asUser(params.actorUserId, (c) => this.recordIn(c, params));
    } catch (err) {
      this.failures++;
      this.logger.error(`audit write failed: ${(err as Error).message}`);
    }
  }
}

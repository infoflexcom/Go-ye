import { Injectable, NotFoundException } from '@nestjs/common';
import { AuditService } from '../common/audit.service';
import {
  SecuritySettingModel,
  SecuritySettingsModel,
  UnlockResultModel,
} from '../common/api-models';
import { checkConfiguration } from '../common/security';
import { DbService, RequestUser } from '../db/db.service';

/**
 * Phase 4.4 — reads the security settings and performs the manual unlock.
 *
 * The settings are stored in a table rather than only in code so a deployment can
 * be audited for what it is running with: "which build, with which lockout
 * threshold, on which date" is a question an assessor asks and a `.env` file on a
 * server cannot answer afterwards.
 */
@Injectable()
export class SecurityService {
  constructor(
    private readonly db: DbService,
    private readonly audit: AuditService,
  ) {}

  async settings(user: RequestUser): Promise<SecuritySettingsModel> {
    // Must run as the caller: the table is RLS-protected, and an unscoped query
    // returns nothing (which would read as "no settings configured").
    const rows = await this.db.asUser(
      user.id,
      async (c) =>
        (
          await c.query<{ key: string; value: string; updated_at: string }>(
            'SELECT key, value, updated_at FROM security_settings ORDER BY key',
          )
        ).rows,
    );

    return {
      settings: rows.map((r): SecuritySettingModel => ({
        key: r.key,
        value: r.value,
        updatedAt: r.updated_at,
      })),
      // The same checks that gate the production boot, surfaced where an Admin
      // can see them without reading the server log after a failed deploy.
      problems: checkConfiguration(process.env),
    };
  }

  /**
   * Clear a lockout. There is no self-service reset because the point of the lock
   * is to stop a guesser; an Admin who has spoken to the person on the phone can
   * remove it, and the trail records that they did.
   */
  async unlock(user: RequestUser, id: string): Promise<UnlockResultModel> {
    return this.db.asUser(user.id, async (c) => {
      // RETURNING reports the NEW row, so the count that was cleared is read from
      // the row before the update — the number is what the Admin is told.
      const res = await c.query<{ cleared: number }>(
        `WITH before AS (
           SELECT id, failed_logins FROM users WHERE id = $1 FOR UPDATE
         )
         UPDATE users u SET failed_logins = 0, locked_until = NULL
           FROM before b WHERE u.id = b.id
         RETURNING b.failed_logins AS cleared, u.id`,
        [id],
      );
      // RLS already hid users outside the Admin's reach; 404 either way, so an
      // Admin cannot enumerate accounts by probing ids.
      if (!res.rows[0]) throw new NotFoundException('User not found.');

      await this.audit.recordIn(c, {
        actorUserId: user.id,
        action: 'login_locked',
        entity: 'users',
        entityId: id,
        details: { unlocked: true, clearedFailures: res.rows[0].cleared },
      });

      return {
        userId: id,
        ok: true,
        clearedFailures: res.rows[0].cleared,
      };
    });
  }
}

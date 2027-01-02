import { Injectable, NotFoundException } from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';
import {
  MessageBlocked,
  MessagingService,
} from '../integrations/messaging.service';

export interface NotificationRow {
  id: string;
  convert_id: string | null;
  kind: string;
  body: string;
  created_at: string;
  read_at: string | null;
}

/** A push is retried until this many refusals, then marked failed. */
export const PUSH_MAX_ATTEMPTS = 5;

export interface DispatchSummary {
  /** The push provider that would carry the messages (\"none\" or \"mock\" means nothing is sent). */
  provider: string;
  configured: boolean;
  considered: number;
  sent: number;
  failed: number;
  /** Still pending: no real provider, no device yet, or the monthly push cap reached. */
  waiting: number;
  /** Device tokens the vendor reported dead (unregistered), deleted this run. */
  invalidTokensRemoved: number;
  /** Device tokens past the 60-day retention window, purged this run (idempotent). */
  staleTokensPurged: number;
}

/**
 * A claim left by a process that died mid-send is taken over after this long.
 * See migration 028: this is the only way a notification can go out twice.
 */
export const PUSH_CLAIM_TIMEOUT_MINUTES = 10;

/**
 * In-app inbox, and push delivery on top of it.
 *
 * Rows are written by database triggers on reassignment (migration 025), never by
 * the app. A push is a best-effort copy: the row stays in the inbox either way.
 */
@Injectable()
export class NotificationsService {
  constructor(
    private readonly db: DbService,
    private readonly messaging: MessagingService,
  ) {}

  async list(user: RequestUser): Promise<NotificationRow[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<NotificationRow>(
        `SELECT id, convert_id, kind, body, created_at, read_at
           FROM notifications
         WHERE recipient_user_id = $1
         ORDER BY read_at IS NOT NULL, created_at DESC
          LIMIT 200`,
        [user.id],
      );
      return res.rows;
    });
  }

  async markRead(user: RequestUser, id: string): Promise<NotificationRow> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<NotificationRow>(
        `UPDATE notifications SET read_at = COALESCE(read_at, now())
          WHERE id = $1 AND recipient_user_id = $2
         RETURNING id, convert_id, kind, body, created_at, read_at`,
        [id, user.id],
      );
      if (!res.rows[0])
        throw new NotFoundException('Notification not found, or not yours.');
      return res.rows[0];
    });
  }

  /**
   * Sends pending pushes to each recipient's registered devices (device_tokens).
   *
   * Runs every minute from the scheduler (jobs/), and on demand from the Admin
   * route. Two runs, on one or several instances, never send the same row:
   *
   *  1. CLAIM. Pending rows move to `sending` in one committed transaction, picked
   *     with FOR UPDATE SKIP LOCKED. A concurrent run skips a claimed row.
   *  2. SEND. Each claimed row is sent, then finalised in its own short
   *     transaction (sent, failed, or back to pending).
   *  3. RELEASE. If the run throws, the rows it claimed and did not finish go back
   *     to pending, so the scheduler's retry sends them.
   *
   * Only a real push provider sends. With the mock, or none, nothing is sent and
   * nothing is marked sent: a mock must never look like delivery. Cap refusals and
   * missing devices leave the row pending. Vendor refusals count as attempts.
   */
  async dispatchPending(limit = 100): Promise<DispatchSummary> {
    // Housekeeping, as before: the scheduled daily purge does the same work, and a
    // second run in the same day removes nothing.
    const staleTokensPurged = await this.purgeStaleDeviceTokens();
    const push = this.messaging.channel('push');
    const real = !!push && push.providerName !== 'mock';
    const summary: DispatchSummary = {
      provider: push?.providerName ?? 'none',
      configured: real,
      considered: 0,
      sent: 0,
      failed: 0,
      waiting: 0,
      invalidTokensRemoved: 0,
      staleTokensPurged,
    };
    if (!real) {
      const n = await this.db.asJob(async (c) => {
        const r = await c.query<{ n: number }>(
          "SELECT count(*)::int AS n FROM notifications WHERE push_status = 'pending'",
        );
        return r.rows[0].n;
      });
      summary.considered = n;
      summary.waiting = n;
      return summary;
    }

    // 1. Claim, committed before anything is sent.
    const claimed = await this.db.asJob(async (c) => {
      const r = await c.query<ClaimedNotification>(
        `UPDATE notifications
            SET push_status = 'sending', push_claimed_at = now()
          WHERE id IN (
                SELECT id FROM notifications
                 WHERE push_status = 'pending'
                    OR (push_status = 'sending'
                        AND push_claimed_at < now() - make_interval(mins => $2))
                 ORDER BY created_at
                 LIMIT $1
                   FOR UPDATE SKIP LOCKED)
         RETURNING id, recipient_user_id, kind, body, push_attempts`,
        [limit, PUSH_CLAIM_TIMEOUT_MINUTES],
      );
      return r.rows;
    });
    summary.considered = claimed.length;

    // 2 and 3. Send each claimed row; release the unfinished ones if anything throws.
    const unfinished = new Set(claimed.map((n) => n.id));
    try {
      for (const n of claimed) {
        await this.sendClaimed(n, summary);
        unfinished.delete(n.id);
      }
    } catch (e) {
      if (unfinished.size > 0) {
        await this.db.asJob((c) =>
          c.query(
            `UPDATE notifications SET push_status = 'pending', push_claimed_at = NULL
              WHERE id = ANY($1::uuid[]) AND push_status = 'sending'`,
            [[...unfinished]],
          ),
        );
      }
      throw e;
    }
    return summary;
  }

  /** Sends one claimed row to its devices and finalises it. */
  private async sendClaimed(
    n: ClaimedNotification,
    summary: DispatchSummary,
  ): Promise<void> {
    const devices = await this.db.asJob(async (c) => {
      const r = await c.query<{ token: string }>(
        'SELECT token FROM device_tokens WHERE user_id = $1',
        [n.recipient_user_id],
      );
      return r.rows;
    });
    if (devices.length === 0) {
      await this.finalizePush(n.id, 'pending', n.push_attempts);
      summary.waiting++;
      return;
    }
    let delivered = false;
    let capped = false;
    let refused = false;
    const dead: string[] = [];
    for (const d of devices) {
      try {
        const result = await this.messaging.send({
          to: d.token,
          channel: 'push',
          kind: 'assignment',
          body: n.body,
          data: { kind: n.kind, notification_id: n.id },
        });
        if (result.accepted) {
          delivered = true;
        } else {
          refused = true;
          // The vendor says this address is dead: no retry can reach it, so the
          // row goes. The token value is not logged.
          if (result.tokenInvalid) dead.push(d.token);
        }
      } catch (e) {
        if (e instanceof MessageBlocked && e.reason === 'cap_reached') {
          capped = true;
        } else {
          throw e;
        }
      }
    }
    if (dead.length > 0) {
      const gone = await this.db.asJob((c) =>
        c.query('DELETE FROM device_tokens WHERE token = ANY($1::text[])', [
          dead,
        ]),
      );
      summary.invalidTokensRemoved += gone.rowCount ?? 0;
    }
    if (delivered) {
      await this.finalizePush(n.id, 'sent', n.push_attempts + 1);
      summary.sent++;
    } else if (capped && !refused) {
      // The monthly cap, not the vendor: nothing was attempted, so no attempt is counted.
      await this.finalizePush(n.id, 'pending', n.push_attempts);
      summary.waiting++;
    } else {
      const attempts = n.push_attempts + 1;
      const status = attempts >= PUSH_MAX_ATTEMPTS ? 'failed' : 'pending';
      await this.finalizePush(n.id, status, attempts);
      if (status === 'failed') summary.failed++;
      else summary.waiting++;
    }
  }

  private async finalizePush(
    id: string,
    status: 'pending' | 'sent' | 'failed',
    attempts: number,
  ): Promise<void> {
    await this.db.asJob((c) =>
      c.query(
        `UPDATE notifications
            SET push_status = $2, push_attempts = $3, push_claimed_at = NULL
          WHERE id = $1`,
        [id, status, attempts],
      ),
    );
  }

  /**
   * Removes device tokens not refreshed within the retention window (retention_policy,
   * `device_tokens`, 60 days). Runs daily from the scheduler, and at the start of each
   * dispatch. `asOf` exists so a test
   * can run it on a simulated clock; production passes nothing and gets now().
   * Idempotent: a second run removes nothing new.
   */
  async purgeStaleDeviceTokens(asOf?: Date): Promise<number> {
    return this.db.asJob(async (c) => {
      if (asOf) {
        await c.query("SELECT set_config('app.clock', $1, true)", [
          asOf.toISOString(),
        ]);
      }
      const r = await c.query<{ n: number }>(
        'SELECT device_tokens_purge_stale() AS n',
      );
      return r.rows[0].n;
    });
  }
}

interface ClaimedNotification {
  id: string;
  recipient_user_id: string;
  kind: string;
  body: string;
  push_attempts: number;
}

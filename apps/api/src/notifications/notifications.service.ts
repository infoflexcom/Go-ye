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
  /** The push provider that would carry the messages ("none" or "mock" means nothing is sent). */
  provider: string;
  configured: boolean;
  considered: number;
  sent: number;
  failed: number;
  /** Still pending: no real provider, no device yet, or the monthly push cap reached. */
  waiting: number;
  /** Device tokens the vendor reported dead (unregistered), deleted this run. */
  invalidTokensRemoved: number;
  /** Device tokens not refreshed within the 60-day retention window, purged this run. */
  staleTokensPurged: number;
}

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
   * Only a real push provider sends. With the mock, or none, nothing is sent and
   * nothing is marked sent: a mock must never look like delivery. Cap refusals
   * and missing devices leave the row pending, so it goes out later. Vendor
   * refusals count as attempts. It is a job across users, so it runs through the
   * job connection (DbService.asJob), never a request.
   */
  async dispatchPending(limit = 100): Promise<DispatchSummary> {
    const push = this.messaging.channel('push');
    const real = !!push && push.providerName !== 'mock';
    // Stale-token purge runs on every dispatch, even with no provider: it is
    // housekeeping for the device table and does not depend on sending.
    const staleTokensPurged = await this.db.asJob(async (c) => {
      const r = await c.query<{ n: number }>(
        'SELECT device_tokens_purge_stale() AS n',
      );
      return r.rows[0].n;
    });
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
    return this.db.asJob(async (c) => {
      const rows = await c.query<{
        id: string;
        recipient_user_id: string;
        kind: string;
        body: string;
        push_attempts: number;
      }>(
        `SELECT id, recipient_user_id, kind, body, push_attempts
           FROM notifications
          WHERE push_status = 'pending'
          ORDER BY created_at
          LIMIT $1
            FOR UPDATE SKIP LOCKED`,
        [limit],
      );
      summary.considered = rows.rows.length;
      for (const n of rows.rows) {
        const devices = await c.query<{ token: string }>(
          'SELECT token FROM device_tokens WHERE user_id = $1',
          [n.recipient_user_id],
        );
        if (devices.rows.length === 0) {
          summary.waiting++;
          continue;
        }
        let delivered = false;
        let capped = false;
        let refused = false;
        for (const d of devices.rows) {
          try {
            const result = await this.messaging.send({
              to: d.token,
              channel: 'push',
              kind: 'assignment',
              body: n.body,
              data: { kind: n.kind, notification_id: n.id },
            });
            if (result.accepted) delivered = true;
            else refused = true;
            // The vendor says this address is dead: no retry can reach it, so
            // the row goes. The token value is not logged.
            if (!result.accepted && result.tokenInvalid) {
              const gone = await c.query(
                'DELETE FROM device_tokens WHERE token = $1',
                [d.token],
              );
              summary.invalidTokensRemoved += gone.rowCount ?? 0;
            }
          } catch (e) {
            if (e instanceof MessageBlocked && e.reason === 'cap_reached') {
              capped = true;
            } else {
              throw e;
            }
          }
        }
        if (delivered) {
          await c.query(
            "UPDATE notifications SET push_status = 'sent', push_attempts = push_attempts + 1 WHERE id = $1",
            [n.id],
          );
          summary.sent++;
        } else if (capped && !refused) {
          // The monthly cap, not the vendor: nothing was attempted, so no attempt is counted.
          summary.waiting++;
        } else {
          const attempts = n.push_attempts + 1;
          const status = attempts >= PUSH_MAX_ATTEMPTS ? 'failed' : 'pending';
          await c.query(
            'UPDATE notifications SET push_status = $2, push_attempts = $3 WHERE id = $1',
            [n.id, status, attempts],
          );
          if (status === 'failed') summary.failed++;
          else summary.waiting++;
        }
      }
      return summary;
    });
  }
}

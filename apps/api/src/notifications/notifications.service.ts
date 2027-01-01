import { Injectable, NotFoundException } from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';

export interface NotificationRow {
  id: string;
  convert_id: string | null;
  kind: string;
  body: string;
  created_at: string;
  read_at: string | null;
}

/**
 * In-app inbox. Rows are written by database triggers on reassignment
 * (migration 025), never by the app, so nobody can notify someone else.
 * Each user reads only their own rows (RLS) and may mark them read.
 */
@Injectable()
export class NotificationsService {
  constructor(private readonly db: DbService) {}

  async list(user: RequestUser): Promise<NotificationRow[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<NotificationRow>(
        `SELECT id, convert_id, kind, body, created_at, read_at
           FROM notifications
          ORDER BY read_at IS NOT NULL, created_at DESC
          LIMIT 200`,
      );
      return res.rows;
    });
  }

  async markRead(user: RequestUser, id: string): Promise<NotificationRow> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<NotificationRow>(
        `UPDATE notifications SET read_at = COALESCE(read_at, now())
          WHERE id = $1
         RETURNING id, convert_id, kind, body, created_at, read_at`,
        [id],
      );
      if (!res.rows[0])
        throw new NotFoundException('Notification not found, or not yours.');
      return res.rows[0];
    });
  }
}

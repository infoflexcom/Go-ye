import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PoolClient, QueryResultRow } from 'pg';
import { DbService, RequestUser } from '../db/db.service';

export type TaskKind = 'call' | 'pray' | 'visit' | 'check_in';

/**
 * Anything that can run a query: the pool wrapper (which returns rows) or a
 * transaction client (which returns a QueryResult). One union keeps the
 * scheduler usable from both without lying about either shape.
 */
export type Queryable = {
  query<R extends QueryResultRow = QueryResultRow>(
    sql: string,
    params?: unknown[],
  ): Promise<R[] | { rows: R[]; rowCount?: number | null }>;
};

export interface FollowupAssignee {
  id: string;
  name: string;
  role: string;
  unit_name: string;
}

export interface FollowupTask {
  id: string;
  convert_id: string;
  convert_name: string;
  convert_phone: string | null;
  assigned_user_id: string | null;
  assigned_user_name: string | null;
  kind: TaskKind;
  due_at: string;
  status: 'pending' | 'done' | 'skipped';
  outcome: string | null;
  completed_at: string | null;
  escalation_level: number;
  escalated_to_user_id: string | null;
  org_unit_id: string | null;
  overdue: boolean;
}

/** The reminder ladder from the Master Spec, in hours after the decision. */
export const TASK_LADDER: Array<{
  kind: TaskKind;
  hours: number;
  label: string;
}> = [
  { kind: 'call', hours: 24, label: 'Day 1 — call' },
  { kind: 'pray', hours: 72, label: 'Day 3 — pray with them' },
  { kind: 'visit', hours: 168, label: 'Day 7 — visit' },
  { kind: 'check_in', hours: 336, label: 'Week 2 — check in' },
];

/**
 * Follow-up reminders (Module C).
 *
 * Escalation walks the hierarchy: worker -> the unit's pastor/leader -> the area
 * leader above them. It is driven by `escalateOverdue()` so a simulated clock can
 * prove the ladder without waiting a week (D-21).
 */
@Injectable()
export class FollowupService {
  constructor(private readonly db: DbService) {}

  /**
   * Creates the Day 1/3/7 (+week 2) tasks for a convert. Idempotent per kind.
   *
   * Takes the caller's transaction client when it has one: the tasks must be
   * written with `app.user_id` set, or RLS refuses the insert (and, because it
   * shares the convert's transaction, the convert with it).
   */
  async scheduleForConvert(
    convertId: string,
    orgUnitId: string,
    assignedUserId: string | null,
    decisionDate: Date,
    client?: Queryable,
  ): Promise<number> {
    let created = 0;
    for (const step of TASK_LADDER) {
      const due = new Date(decisionDate.getTime() + step.hours * 3600_000);
      // RETURNING lets one statement report whether it inserted anything, on
      // both the pool wrapper (rows) and a transaction client (QueryResult).
      const res = await (client ?? this.db).query<{ id: string }>(
        `INSERT INTO followup_tasks
           (convert_id, assigned_user_id, kind, due_at, org_unit_id)
         SELECT $1, $2, $3::task_kind, $4, $5
          WHERE NOT EXISTS (
            SELECT 1 FROM followup_tasks
             WHERE convert_id = $1 AND kind = $3::task_kind
          )
         RETURNING id`,
        [convertId, assignedUserId, step.kind, due, orgUnitId],
      );
      created += Array.isArray(res) ? res.length : res.rows.length;
    }
    return created;
  }

  /**
   * People the caller may assign to follow a decision up: active users whose unit
   * sits inside the caller's own subtree (Admin: anyone with a unit). The same
   * rule the database enforces on the assignment (migration 023), so the picker
   * never offers someone the save would refuse.
   */
  async assignees(user: RequestUser): Promise<FollowupAssignee[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<FollowupAssignee>(
        `SELECT u.id, u.name, u.role::text AS role, o.name AS unit_name
           FROM users u
           JOIN org_units o ON o.id = u.org_unit_id
          WHERE u.is_active
            AND app_can_assign_followup(u.id)
          ORDER BY o.path, u.name`,
      );
      return res.rows;
    });
  }

  /** "Today" list: due now or overdue, in my scope. */
  async list(
    user: RequestUser,
    opts: { scope?: 'today' | 'overdue' | 'all'; assignee?: 'me' | 'any' } = {},
  ): Promise<FollowupTask[]> {
    const scope = opts.scope ?? 'today';
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<FollowupTask>(
        `${TASK_SELECT}
          WHERE t.status = 'pending'
            AND ($1 = 'all'
                 OR ($1 = 'overdue' AND t.due_at < now())
                 OR ($1 = 'today' AND t.due_at < now() + interval '1 day'))
            AND ($2 = 'any' OR t.assigned_user_id = $3)
          ORDER BY t.due_at`,
        [scope, opts.assignee ?? 'any', user.id],
      );
      return res.rows;
    });
  }

  /** Marks a task done with an outcome note; writes the follow-up log too. */
  async complete(
    user: RequestUser,
    taskId: string,
    outcome: string,
  ): Promise<FollowupTask> {
    if (!outcome || outcome.trim().length < 2) {
      throw new BadRequestException('An outcome note is required.');
    }
    return this.db.asUser(user.id, async (c) => {
      const updated = await c.query(
        `UPDATE followup_tasks
            SET status = 'done', outcome = $2, completed_at = now()
          WHERE id = $1 AND status = 'pending'
          RETURNING id, convert_id`,
        [taskId, outcome.trim()],
      );
      if (!updated.rows[0])
        throw new NotFoundException('Task not found or already done.');
      await c.query(
        `INSERT INTO followup_logs (convert_id, task_id, logged_by_user_id, outcome)
         VALUES ($1, $2, $3, $4)`,
        [updated.rows[0].convert_id, taskId, user.id, outcome.trim()],
      );
      const res = await c.query<FollowupTask>(
        `${TASK_SELECT} WHERE t.id = $1`,
        [taskId],
      );
      return res.rows[0];
    });
  }

  /**
   * Escalates overdue tasks one step along worker -> pastor -> area leader, for
   * the caller's own visibility (the manual route; RLS applies). Each call moves a
   * task one step, as it always has.
   *
   * `now` is injectable so the suite can jump a week (D-21).
   */
  async escalateOverdue(
    user: RequestUser,
    now?: Date,
  ): Promise<Array<{ taskId: string; level: number; to: string | null }>> {
    return this.db.asUser(user.id, (c) =>
      this.escalateWith(c, now ?? new Date(), 0),
    );
  }

  /**
   * The scheduled pass (hourly, from the scheduler). A system job over every unit,
   * so it runs through asJob, not as a user.
   *
   * Idempotent: with `minGapHours` > 0, a task escalated less than that long ago is
   * skipped. So an hourly run moves each overdue task at most one step per day,
   * and a second run in the same hour changes nothing.
   */
  async escalateScheduled(opts: {
    asOf?: Date;
    minGapHours: number;
  }): Promise<Array<{ taskId: string; level: number; to: string | null }>> {
    return this.db.asJob((c) =>
      this.escalateWith(c, opts.asOf ?? new Date(), opts.minGapHours),
    );
  }

  private async escalateWith(
    c: PoolClient,
    now: Date,
    minGapHours: number,
  ): Promise<Array<{ taskId: string; level: number; to: string | null }>> {
    const gap =
      minGapHours > 0
        ? `AND (t.escalated_at IS NULL
                  OR t.escalated_at <= $1::timestamptz - make_interval(hours => $2::int))`
        : '';
    const params: unknown[] = minGapHours > 0 ? [now, minGapHours] : [now];
    const res = await c.query(
      `SELECT t.id, t.escalation_level, t.org_unit_id, t.assigned_user_id,
                t.due_at,
                (SELECT u.id FROM users u
                  WHERE u.org_unit_id = t.org_unit_id
                    AND u.role IN ('PARISH_PASTOR_ADMIN','AREA_LEADER','ZONE_LEADER')
                    AND u.is_active
                  ORDER BY CASE u.role
                             WHEN 'PARISH_PASTOR_ADMIN' THEN 1
                             WHEN 'AREA_LEADER' THEN 2
                             ELSE 3 END
                  LIMIT 1) AS pastor_id,
                (SELECT p.id FROM org_units child
                   JOIN org_units p ON p.id = child.parent_id
                  WHERE child.id = t.org_unit_id) AS parent_unit_id
           FROM followup_tasks t
          WHERE t.status = 'pending'
            AND t.due_at < $1::timestamptz
            AND t.escalation_level < 2
            ${gap}`,
      params,
    );

    const moved: Array<{ taskId: string; level: number; to: string | null }> =
      [];
    for (const row of res.rows) {
      let to: string | null = null;
      const level = row.escalation_level + 1;
      if (level === 1) {
        to = row.pastor_id;
      } else {
        // Step 2: whoever leads the parent unit (the area above the parish).
        const leader = await c.query<{ id: string }>(
          `SELECT u.id FROM users u
              WHERE u.org_unit_id = $1 AND u.is_active
              ORDER BY u.created_at LIMIT 1`,
          [row.parent_unit_id],
        );
        to = leader.rows[0]?.id ?? null;
      }
      if (!to) continue; // nobody above: leave it for an Admin to see as overdue
      await c.query(
        `UPDATE followup_tasks
              SET escalation_level = $2,
                  escalated_to_user_id = $3,
                  escalated_at = $4::timestamptz,
                  assigned_user_id = COALESCE($3, assigned_user_id)
            WHERE id = $1`,
        [row.id, level, to, now],
      );
      moved.push({ taskId: row.id, level, to });
    }
    return moved;
  }

  /** Counters for the shell's follow-up tab. */
  async summary(user: RequestUser): Promise<{
    dueToday: number;
    overdue: number;
    doneThisWeek: number;
    completionRate: number;
  }> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT
           (SELECT count(*)::int FROM followup_tasks
             WHERE status = 'pending' AND due_at < now() + interval '1 day') AS "dueToday",
           (SELECT count(*)::int FROM followup_tasks
             WHERE status = 'pending' AND due_at < now()) AS "overdue",
           (SELECT count(*)::int FROM followup_tasks
             WHERE status = 'done' AND completed_at > now() - interval '7 days') AS "doneThisWeek",
           COALESCE((SELECT round(100.0 * count(*) FILTER (WHERE status = 'done')
                                    / NULLIF(count(*), 0))::int
                       FROM followup_tasks), 0) AS "completionRate"`,
      );
      return res.rows[0];
    });
  }
}

const TASK_SELECT = `
SELECT t.id, t.convert_id, c.full_name AS convert_name, c.phone AS convert_phone,
       t.assigned_user_id, u.name AS assigned_user_name,
       t.kind::text AS kind, t.due_at, t.status::text AS status, t.outcome,
       t.completed_at, t.escalation_level, t.escalated_to_user_id, t.org_unit_id,
       (t.status = 'pending' AND t.due_at < now()) AS overdue
  FROM followup_tasks t
  JOIN converts c ON c.id = t.convert_id
  LEFT JOIN users u ON u.id = t.assigned_user_id
`;

import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { RequestUser } from '../db/db.service';
import { DbService } from '../db/db.service';

/** The categories a feedback message may be filed under (mirrors 021's CHECK). */
export const FEEDBACK_CATEGORIES = [
  'bug',
  'question',
  'praise',
  'complaint',
  'other',
] as const;
export type FeedbackCategory = (typeof FEEDBACK_CATEGORIES)[number];

export const FEEDBACK_STATUSES = [
  'new',
  'in_progress',
  'answered',
  'closed',
] as const;
export type FeedbackStatus = (typeof FEEDBACK_STATUSES)[number];

export const FEATURE_STATUSES = [
  'proposed',
  'planned',
  'declined',
  'shipped',
] as const;
export type FeatureStatus = (typeof FEATURE_STATUSES)[number];

export interface FeedbackRow {
  id: string;
  user_id: string | null;
  user_name: string;
  user_role: string;
  org_unit_id: string | null;
  category: FeedbackCategory;
  body: string;
  screen: string | null;
  app_version: string | null;
  status: FeedbackStatus;
  admin_note: string | null;
  handled_by: string | null;
  handled_at: string | null;
  created_at: string;
  updated_at: string;
}

export interface FeatureRequestRow {
  id: string;
  user_id: string | null;
  user_name: string;
  user_role: string;
  title: string;
  detail: string;
  status: FeatureStatus;
  shipped_in: string | null;
  admin_note: string | null;
  /** The count the log sorts on. */
  votes: number;
  /** Whether the caller has voted for this idea. */
  voted: boolean;
  created_at: string;
  updated_at: string;
}

export interface FeedbackInbox {
  /** Newest first, unhandled first. */
  items: FeedbackRow[];
  total: number;
  /**
   * Counts per state, so the screen can show the shape without paging.
   *
   * Named per state rather than a map, and `newCount` rather than `new`: a Dart
   * field called `new` is a reserved word that the generator escapes to `new_`.
   */
  counts: {
    newCount: number;
    inProgress: number;
    answered: number;
    closed: number;
  };
}

export interface CreateFeedback {
  category: FeedbackCategory;
  body: string;
  screen?: string;
  appVersion?: string;
}

export interface CreateFeatureRequest {
  title: string;
  detail?: string;
}

/** Longest message the API accepts; 021 enforces the same bound as a backstop. */
export const MAX_BODY = 4000;
export const MAX_TITLE = 200;
export const MIN_TITLE = 3;

/**
 * In-app feedback and the feature-request log (Phase 8.3).
 *
 * Every method runs through `db.asUser`, so the RLS policies in 021 are the
 * thing deciding what is visible: a user reads their own messages, Admin reads
 * the inbox. This service does not re-implement that rule in TypeScript — two
 * copies of an access rule is one copy too many, and the copy in the database is
 * the one that cannot be bypassed.
 *
 * What it does own is the *shape* of the answers: trimming, bounding, and
 * refusing input that would otherwise reach a CHECK constraint and surface as a
 * 500.
 */
@Injectable()
export class FeedbackService {
  constructor(private readonly db: DbService) {}

  private static text(value: string | undefined | null, max: number): string {
    return (value ?? '').trim().slice(0, max);
  }

  /**
   * Files a message from the signed-in user.
   *
   * The author fields are copied from the caller, never taken from the request
   * body: a client that could name itself could file a defect as somebody else.
   */
  async create(
    caller: RequestUser,
    input: CreateFeedback,
  ): Promise<FeedbackRow> {
    const body = FeedbackService.text(input.body, MAX_BODY);
    if (body.length === 0) {
      throw new BadRequestException({
        code: 'validation_failed',
        message: 'One or more fields are invalid.',
        fields: { body: 'required' },
      });
    }
    if (!FEEDBACK_CATEGORIES.includes(input.category)) {
      throw new BadRequestException({
        code: 'validation_failed',
        message: 'One or more fields are invalid.',
        fields: { category: 'unsupported' },
      });
    }

    return this.db.asUser(caller.id, async (c) => {
      const rows = (
        await c.query<FeedbackRow>(
          `INSERT INTO feedback
           (user_id, user_name, user_role, org_unit_id, org_unit_path,
            category, body, screen, app_version)
         SELECT $1::uuid, $2, $3, u.org_unit_id, ou.path, $4, $5, $6, $7
           FROM users u
           LEFT JOIN org_units ou ON ou.id = u.org_unit_id
          WHERE u.id = $1::uuid
         RETURNING id, user_id, user_name, user_role, org_unit_id, category, body,
                   screen, app_version, status, admin_note, handled_by, handled_at,
                   created_at, updated_at`,
          [
            caller.id,
            caller.name ?? '',
            caller.role,
            input.category,
            body,
            input.screen ?? null,
            input.appVersion ?? null,
          ],
        )
      ).rows;
      const row = rows[0];
      // The INSERT ... SELECT produced no row, which means the caller's own users
      // row is gone (erased between the token being issued and now).
      if (!row) throw new NotFoundException({ code: 'user_not_found' });
      return row;
    });
  }

  /** The caller's own messages, newest first. */
  async mine(caller: RequestUser): Promise<FeedbackRow[]> {
    return this.db.asUser(
      caller.id,
      async (c) =>
        (
          await c.query<FeedbackRow>(
            `SELECT id, user_id, user_name, user_role, org_unit_id, category, body,
                  screen, app_version, status, admin_note, handled_by, handled_at,
                  created_at, updated_at
             FROM feedback
            WHERE user_id = $1::uuid
            ORDER BY created_at DESC
            LIMIT 200`,
            [caller.id],
          )
        ).rows,
    );
  }

  /**
   * The Admin inbox.
   *
   * `status` narrows to one state; without it, unhandled first. The counts are
   * computed in the same round trip as the page, so the header cannot disagree
   * with the list under it.
   */
  async inbox(
    caller: RequestUser,
    opts: { status?: FeedbackStatus; limit?: number; offset?: number } = {},
  ): Promise<FeedbackInbox> {
    const limit = Math.min(Math.max(opts.limit ?? 50, 1), 200);
    const offset = Math.max(opts.offset ?? 0, 0);

    return this.db.asUser(caller.id, async (c) => {
      const items = (
        await c.query<FeedbackRow>(
          `SELECT id, user_id, user_name, user_role, org_unit_id, category, body,
                screen, app_version, status, admin_note, handled_by, handled_at,
                created_at, updated_at
           FROM feedback
          WHERE ($1::text IS NULL OR status = $1::text)
          ORDER BY (status = 'new') DESC, created_at DESC
          LIMIT $2 OFFSET $3`,
          [opts.status ?? null, limit, offset],
        )
      ).rows;

      const counts = (
        await c.query<{ status: FeedbackStatus; n: string }>(
          `SELECT status, count(*)::text AS n FROM feedback GROUP BY status`,
        )
      ).rows;

      const counts_ = { newCount: 0, inProgress: 0, answered: 0, closed: 0 };
      let total = 0;
      for (const row of counts) {
        const n = Number(row.n);
        // A state the API does not name is still counted in the total, so the
        // header cannot disagree with the sum of its own parts.
        if (row.status === 'new') counts_.newCount = n;
        else if (row.status === 'in_progress') counts_.inProgress = n;
        else if (row.status === 'answered') counts_.answered = n;
        else if (row.status === 'closed') counts_.closed = n;
        total += n;
      }

      return { items, total, counts: counts_ };
    });
  }

  /** Records what Admin did about a message. */
  async update(
    caller: RequestUser,
    id: string,
    patch: { status?: FeedbackStatus; adminNote?: string },
  ): Promise<FeedbackRow> {
    if (patch.status && !FEEDBACK_STATUSES.includes(patch.status)) {
      throw new BadRequestException({
        code: 'validation_failed',
        message: 'One or more fields are invalid.',
        fields: { status: 'unsupported' },
      });
    }

    return this.db.asUser(caller.id, async (c) => {
      const rows = (
        await c.query<FeedbackRow>(
          `UPDATE feedback
            SET status     = COALESCE($2::text, status),
                admin_note = COALESCE($3::text, admin_note),
                handled_by = $1::uuid,
                handled_at = now()
          WHERE id = $4::uuid
          RETURNING id, user_id, user_name, user_role, org_unit_id, category, body,
                    screen, app_version, status, admin_note, handled_by, handled_at,
                    created_at, updated_at`,
          [caller.id, patch.status ?? null, patch.adminNote ?? null, id],
        )
      ).rows;
      const row = rows[0];
      // Not found and not yours are the same answer: RLS filtered it, and a
      // distinct 403 would confirm the message exists.
      if (!row) throw new NotFoundException({ code: 'feedback_not_found' });
      return row;
    });
  }

  /**
   * The feature-request log.
   *
   * Every signed-in user may read it — an idea nobody can see cannot gather
   * support — with the caller's own vote marked. Ordering is most-wanted first.
   */
  async features(
    caller: RequestUser,
    status?: FeatureStatus,
  ): Promise<FeatureRequestRow[]> {
    if (status && !FEATURE_STATUSES.includes(status)) {
      throw new BadRequestException({
        code: 'validation_failed',
        message: 'One or more fields are invalid.',
        fields: { status: 'unsupported' },
      });
    }
    return this.db.asUser(
      caller.id,
      async (c) =>
        (
          await c.query<FeatureRequestRow>(
            `SELECT f.id, f.user_id, f.user_name, f.user_role, f.title, f.detail,
                f.status, f.shipped_in, f.admin_note,
                f.vote_count AS votes,
                EXISTS (SELECT 1 FROM feature_request_vote v
                         WHERE v.feature_request_id = f.id
                           AND v.user_id = $1::uuid) AS voted,
                f.created_at, f.updated_at
           FROM feature_request f
          WHERE ($2::text IS NULL OR f.status = $2::text)
          ORDER BY (f.status = 'shipped') ASC, f.vote_count DESC, f.created_at DESC
          LIMIT 200`,
            [caller.id, status ?? null],
          )
        ).rows,
    );
  }

  async createFeature(
    caller: RequestUser,
    input: CreateFeatureRequest,
  ): Promise<FeatureRequestRow> {
    const title = FeedbackService.text(input.title, MAX_TITLE);
    const detail = FeedbackService.text(input.detail, MAX_BODY);
    const fields: Record<string, string> = {};
    if (title.length < MIN_TITLE) fields.title = 'too_short';
    if (Object.keys(fields).length > 0) {
      throw new BadRequestException({
        code: 'validation_failed',
        message: 'One or more fields are invalid.',
        fields,
      });
    }

    return this.db.asUser(caller.id, async (c) => {
      const created = (
        await c.query<{ id: string }>(
          `INSERT INTO feature_request (user_id, user_name, user_role, org_unit_id,
                                      org_unit_path, title, detail)
         SELECT $1::uuid, $2, $3, u.org_unit_id, ou.path, $4, $5
           FROM users u
           LEFT JOIN org_units ou ON ou.id = u.org_unit_id
          WHERE u.id = $1::uuid
         RETURNING id`,
          [caller.id, caller.name ?? '', caller.role, title, detail],
        )
      ).rows;
      const row = created[0];
      if (!row) throw new NotFoundException({ code: 'user_not_found' });

      // The author's own vote is recorded in the vote table too, not just the
      // count — otherwise the log would say they voted for their own idea and
      // the "voted" flag would contradict the count.
      await c.query(
        `INSERT INTO feature_request_vote (feature_request_id, user_id)
         VALUES ($1::uuid, $2::uuid)
         ON CONFLICT DO NOTHING`,
        [row.id, caller.id],
      );

      const fresh = (
        await c.query<FeatureRequestRow>(
          `SELECT f.id, f.user_id, f.user_name, f.user_role, f.title, f.detail,
                f.status, f.shipped_in, f.admin_note,
                f.vote_count AS votes, true AS voted, f.created_at, f.updated_at
           FROM feature_request f WHERE f.id = $1::uuid`,
          [row.id],
        )
      ).rows;
      return fresh[0];
    });
  }

  /**
   * Casts (or withdraws) the caller's vote.
   *
   * The count is recomputed from the vote table rather than incremented, so a
   * double tap cannot drift it. `feature_request_vote`'s primary key is what
   * actually prevents a second vote.
   */
  async vote(
    caller: RequestUser,
    id: string,
    direction: 'add' | 'remove',
  ): Promise<FeatureRequestRow> {
    return this.db.asUser(caller.id, async (c) => {
      if (direction === 'add') {
        await c.query(
          `INSERT INTO feature_request_vote (feature_request_id, user_id)
           VALUES ($1::uuid, $2::uuid)
           ON CONFLICT DO NOTHING`,
          [id, caller.id],
        );
      } else {
        await c.query(
          `DELETE FROM feature_request_vote
            WHERE feature_request_id = $1::uuid AND user_id = $2::uuid`,
          [id, caller.id],
        );
      }

      const rows = (
        await c.query<FeatureRequestRow>(
          `UPDATE feature_request f
            SET vote_count = (SELECT count(*) FROM feature_request_vote v
                               WHERE v.feature_request_id = f.id)
          WHERE f.id = $1::uuid
          RETURNING f.id, f.user_id, f.user_name, f.user_role, f.title, f.detail,
                    f.status, f.shipped_in, f.admin_note,
                    f.vote_count AS votes,
                    EXISTS (SELECT 1 FROM feature_request_vote v
                             WHERE v.feature_request_id = f.id
                               AND v.user_id = $2::uuid) AS voted,
                    f.created_at, f.updated_at`,
          [id, caller.id],
        )
      ).rows;
      const row = rows[0];
      if (!row)
        throw new NotFoundException({ code: 'feature_request_not_found' });
      return row;
    });
  }

  /**
   * Admin decides on an idea and, when it ships, names the release.
   *
   * A `shipped` row without a release is refused: the log's value is that a user
   * can find out *when* their idea arrives, and "shipped" with no version cannot
   * answer that.
   */
  async updateFeature(
    caller: RequestUser,
    id: string,
    patch: { status?: FeatureStatus; shippedIn?: string; adminNote?: string },
  ): Promise<FeatureRequestRow> {
    if (patch.status && !FEATURE_STATUSES.includes(patch.status)) {
      throw new BadRequestException({
        code: 'validation_failed',
        message: 'One or more fields are invalid.',
        fields: { status: 'unsupported' },
      });
    }
    const shippedIn = FeedbackService.text(patch.shippedIn, 40);
    if (patch.status === 'shipped' && shippedIn.length === 0) {
      throw new BadRequestException({
        code: 'validation_failed',
        message: 'One or more fields are invalid.',
        fields: { shippedIn: 'required_when_shipped' },
      });
    }

    return this.db.asUser(caller.id, async (c) => {
      const rows = (
        await c.query<FeatureRequestRow>(
          `UPDATE feature_request f
            SET status     = COALESCE($2::text, f.status),
                shipped_in = CASE WHEN $2::text = 'shipped'
                                  THEN $3::text ELSE f.shipped_in END,
                admin_note = COALESCE($4::text, f.admin_note)
          WHERE f.id = $1::uuid
          RETURNING f.id, f.user_id, f.user_name, f.user_role, f.title, f.detail,
                    f.status, f.shipped_in, f.admin_note,
                    f.vote_count AS votes,
                    EXISTS (SELECT 1 FROM feature_request_vote v
                             WHERE v.feature_request_id = f.id
                               AND v.user_id = $5::uuid) AS voted,
                    f.created_at, f.updated_at`,
          [
            id,
            patch.status ?? null,
            shippedIn || null,
            patch.adminNote ?? null,
            caller.id,
          ],
        )
      ).rows;
      const row = rows[0];
      if (!row)
        throw new NotFoundException({ code: 'feature_request_not_found' });
      return row;
    });
  }
}

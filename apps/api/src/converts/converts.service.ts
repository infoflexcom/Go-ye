import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AuditService } from '../common/audit.service';
import { maskAuditValues } from '../common/mask';
import { ConflictsService } from '../common/conflicts.service';
import { reportError } from '../common/crash-reporting';
import { PoolClient } from 'pg';
import { DbService, RequestUser } from '../db/db.service';
import { FollowupService } from '../followup/followup.service';
import {
  CONVERT_STATUSES,
  CreateConvertDto,
  DEFAULT_VISIBLE_STATUSES,
  ListConvertsQuery,
  PromoteConvertDto,
  UpdateConvertDto,
} from './converts.dto';

/** Largest batch the API accepts; the client splits its queue to match. */
export const MAX_BATCH = 200;

export interface BatchItemResult {
  index: number;
  clientUuid: string | null;
  ok: boolean;
  id?: string;
  ownerOrgUnitId?: string;
  error?: string;
}

export interface BatchResult {
  received: number;
  stored: number;
  failed: number;
  results: BatchItemResult[];
}

const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i;

function isUuid(value: unknown): boolean {
  return typeof value === 'string' && UUID_RE.test(value);
}

/** Turns a driver error into something a client can show, without internals. */
/**
 * True when a per-row failure is the caller's fault (a validation rule, a missing
 * reference, a scope violation) rather than ours.
 *
 * The batch endpoint answers 200 with a per-row outcome, which is right for a sync
 * client — one bad row must not fail the other 199. The cost is that a genuine bug
 * inside `insertOne` turns into `{ok: false, error: 'Could not store this
 * record.'}` and nobody ever sees it. These codes are the "expected" failures;
 * anything else is reported (Phase 5.3).
 */
function isExpectedRowFailure(err: unknown): boolean {
  const code = (err as { code?: string })?.code;
  return (
    code === '42501' || code === '23514' || code === '23503' || code === '23502'
  );
}

function batchError(err: unknown): string {
  const code = (err as { code?: string })?.code;
  if (code === '42501') return 'This unit is outside your scope.';
  if (code === '23514') return (err as Error).message;
  if (code === '23503') return 'Referenced unit does not exist.';
  if (code === '23502') return 'A required field is missing.';
  return 'Could not store this record.';
}

/**
 * Refuses an assignee outside the caller's own subtree, with a message that says
 * why. The database trigger (migration 023) enforces the same rule as a backstop;
 * this runs first so the user sees a sentence rather than "outside your scope".
 */
async function assertCanAssignFollowup(
  c: {
    query: (
      sql: string,
      params: unknown[],
    ) => Promise<{ rows: Array<{ ok: boolean }> }>;
  },
  assigneeId: string | null | undefined,
): Promise<void> {
  if (!assigneeId) return;
  const res = await c.query('SELECT app_can_assign_followup($1::uuid) AS ok', [
    assigneeId,
  ]);
  if (!res.rows[0]?.ok) {
    throw new ForbiddenException(
      'That person is outside your scope, so they cannot follow up this decision.',
    );
  }
}

export interface ConvertRow {
  id: string;
  full_name: string;
  phone: string | null;
  gender: string | null;
  age_range: string | null;
  address: string | null;
  decision_date: string;
  language: string;
  notes: string | null;
  consent_given: boolean;
  consent_timestamp: string;
  owner_org_unit_id: string;
  owner_unit_name?: string;
  /** Who added this decision (migration 001's column, surfaced read-only). */
  registered_by_user_id: string | null;
  /** Recorder's display name: snapshot first, live join as fallback. */
  registered_by_name?: string | null;
  /** Name of the person assigned to follow this decision up, when visible to the caller. */
  assigned_followup_user_name?: string | null;
  assigned_parish_id: string | null;
  assigned_followup_user_id: string | null;
  stage: string;
  status: string;
  /** Monotonic edit version (Phase 4.2); clients echo it back to detect conflicts. */
  version: number;
  created_at: string;
  updated_at: string;
}

/**
 * Column list, parameterised by alias so the same shape works for a plain select
 * (`c`) and for CTE read-back (`i` / `u`). A shared string that hard-codes one
 * alias silently breaks the other (it produced "missing FROM-clause entry for c").
 */
const selectColumns = (alias: string) => `
  ${alias}.id, ${alias}.full_name, ${alias}.phone, ${alias}.gender, ${alias}.age_range,
  ${alias}.address, ${alias}.decision_date, ${alias}.language, ${alias}.notes,
  ${alias}.consent_given, ${alias}.consent_timestamp,
  ${alias}.owner_org_unit_id, o.name AS owner_unit_name,
  ${alias}.registered_by_user_id,
  COALESCE(${alias}.registered_by_name, ru.name) AS registered_by_name,
  ${alias}.assigned_parish_id, ${alias}.assigned_followup_user_id,
  fu.name AS assigned_followup_user_name,
  ${alias}.stage, ${alias}.status, ${alias}.version, ${alias}.created_at,
  ${alias}.updated_at
`;

@Injectable()
export class ConvertsService {
  constructor(
    private readonly db: DbService,
    // Optional so the unit tests can construct the service without a follow-up
    // module; the running app always injects it (see ConvertsModule).
    private readonly followup?: FollowupService,
    // Records an edit that overwrote a newer row (Phase 4.2). Optional so the
    // unit tests can construct the service with two arguments.
    private readonly conflicts?: ConflictsService,
    // Read/write audit of personal data (Phase 4.4); optional for unit tests.
    private readonly audit?: AuditService,
  ) {}

  async list(user: RequestUser, query: ListConvertsQuery) {
    const page = Math.max(1, Number(query.page) || 1);
    const pageSize = Math.min(200, Math.max(1, Number(query.pageSize) || 25));
    const offset = (page - 1) * pageSize;

    return this.db.asUser(user.id, async (c) => {
      // Which statuses are visible. A record erased to `'removed'` is a marker row
      // kept for counts and audit -- its name, phone and address are gone, but so is
      // any reason for a worker to open it. Leaving it in the list made an erasure
      // look like it had failed (COMPLIANCE.md §2, found at the Phase 8 close).
      //
      // `'inactive'` stays visible on purpose: that is what a withdrawn consent looks
      // like, and a pastor who cannot see a withdrawal cannot honour it. Only the
      // caller may ask for `'removed'`, and only by name.
      const statuses = statusFilter(query.status);
      const res = await c.query(
        `SELECT ${selectColumns('c')}
           FROM converts c
           JOIN LATERAL (SELECT app_owner_unit_name(c.owner_org_unit_id) AS name) o ON o.name IS NOT NULL
           LEFT JOIN users ru ON ru.id = c.registered_by_user_id
           LEFT JOIN users fu ON fu.id = c.assigned_followup_user_id
          WHERE ($1::uuid IS NULL OR c.owner_org_unit_id = $1::uuid)
            AND ($2::convert_stage IS NULL OR c.stage = $2::convert_stage)
            AND ($3::text IS NULL OR c.full_name ILIKE '%' || $3 || '%' OR c.phone ILIKE '%' || $3 || '%')
            AND c.status = ANY($4::convert_status[])
          ORDER BY c.created_at DESC
          LIMIT $5 OFFSET $6`,
        [
          query.unitId ?? null,
          query.stage ?? null,
          query.search ?? null,
          statuses,
          pageSize,
          offset,
        ],
      );
      // The same filter as the page above. Two queries that disagree about what is
      // visible produce a total that contradicts the rows under it -- the defect
      // D-33/D-42 records for dashboards, in miniature.
      const total = await c.query<{ count: string }>(
        `SELECT count(*)::text AS count
           FROM converts c
          WHERE ($1::uuid IS NULL OR c.owner_org_unit_id = $1::uuid)
            AND ($2::convert_stage IS NULL OR c.stage = $2::convert_stage)
            AND ($3::text IS NULL OR c.full_name ILIKE '%' || $3 || '%' OR c.phone ILIKE '%' || $3 || '%')
            AND c.status = ANY($4::convert_status[])`,
        [
          query.unitId ?? null,
          query.stage ?? null,
          query.search ?? null,
          statuses,
        ],
      );
      return {
        data: res.rows as ConvertRow[],
        page,
        pageSize,
        total: Number(total.rows[0]?.count ?? 0),
      };
    });
  }

  async get(user: RequestUser, id: string): Promise<ConvertRow> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT ${selectColumns('c')} FROM converts c JOIN LATERAL (SELECT app_owner_unit_name(c.owner_org_unit_id) AS name) o ON o.name IS NOT NULL LEFT JOIN users ru ON ru.id = c.registered_by_user_id LEFT JOIN users fu ON fu.id = c.assigned_followup_user_id WHERE c.id = $1`,
        [id],
      );
      if (!res.rows[0])
        throw new NotFoundException('Convert not found, or not in your scope.');
      const row = res.rows[0] as ConvertRow;
      // Recorded in the same transaction as the read: an audit trail written
      // afterwards cannot prove the read happened if the process dies in between.
      await this.audit?.recordIn(c, {
        actorUserId: user.id,
        action: 'view_convert',
        entity: 'converts',
        entityId: id,
        details: { unitId: row.owner_org_unit_id },
      });
      return row;
    });
  }

  /**
   * Create a convert in `ownerOrgUnitId`.
   *
   * Every level may register into its OWN unit; anything outside the subtree is
   * refused by RLS (SQLSTATE 42501 -> 403). Admin may register anywhere, which is
   * covered by the same policy, so there is no special case in code.
   */
  async create(user: RequestUser, dto: CreateConvertDto): Promise<ConvertRow> {
    if (!dto.consentGiven) {
      throw new BadRequestException(
        'Consent is mandatory before storing a convert.',
      );
    }
    return this.db.asUser(user.id, (c) => this.insertOne(user, dto, c));
  }

  /**
   * Large-batch sync (Phase 4.2): up to 200 records in ONE request.
   *
   * A phone coming back from a week offline has a queue of records; replaying
   * them one request at a time over a 2G link is how a sync never finishes. The
   * batch is processed in a single transaction, item by item, so each row either
   * lands or is reported — one bad row does not roll back the fifty good ones
   * behind it, and the response tells the client exactly which to keep retrying.
   *
   * Idempotency is per row (`client_uuid`), so replaying a batch that was already
   * partly applied is safe and returns the same ids.
   */
  async createBatch(
    user: RequestUser,
    items: CreateConvertDto[],
  ): Promise<BatchResult> {
    if (items.length === 0) {
      throw new BadRequestException('Nothing to sync.');
    }
    if (items.length > MAX_BATCH) {
      throw new BadRequestException(
        `Send at most ${MAX_BATCH} records per batch; split the queue.`,
      );
    }
    return this.db.asUser(user.id, async (c) => {
      const results: BatchItemResult[] = [];
      for (let index = 0; index < items.length; index++) {
        const dto = items[index];
        // Guard the shape first: a row that is not an object, or has no unit,
        // would throw below and take the whole batch down with it.
        if (!dto || typeof dto !== 'object') {
          results.push({
            index,
            clientUuid: null,
            ok: false,
            error: 'Not a record.',
          });
          continue;
        }
        if (!dto.ownerOrgUnitId || !isUuid(dto.ownerOrgUnitId)) {
          results.push({
            index,
            clientUuid: dto.clientUuid ?? null,
            ok: false,
            error: 'ownerOrgUnitId is missing or not a UUID.',
          });
          continue;
        }
        if (dto.clientUuid && !isUuid(dto.clientUuid)) {
          results.push({
            index,
            clientUuid: null,
            ok: false,
            error: 'clientUuid is not a UUID.',
          });
          continue;
        }
        if (!dto.fullName || String(dto.fullName).trim().length < 2) {
          results.push({
            index,
            clientUuid: dto.clientUuid ?? null,
            ok: false,
            error: 'A record needs a name of at least 2 characters.',
          });
          continue;
        }
        if (!dto.consentGiven) {
          results.push({
            index,
            clientUuid: dto.clientUuid ?? null,
            ok: false,
            error: 'Consent is mandatory before storing a convert.',
          });
          continue;
        }
        // A savepoint per row: a duplicate or an RLS refusal on one record must
        // not abort the transaction that carries the rest of the queue.
        await c.query('SAVEPOINT batch_item');
        try {
          const row = await this.insertOne(user, dto, c);
          results.push({
            index,
            clientUuid: dto.clientUuid ?? null,
            ok: true,
            id: row.id,
            ownerOrgUnitId: row.owner_org_unit_id,
          });
          await c.query('RELEASE SAVEPOINT batch_item');
        } catch (err) {
          await c.query('ROLLBACK TO SAVEPOINT batch_item');
          if (!isExpectedRowFailure(err)) {
            // A row that failed for a reason we did not anticipate. The client
            // still gets its per-row error, but this is the only place such a
            // failure can be noticed at all.
            reportError(err, {
              route: 'POST /converts/batch',
              user: { id: user.id, role: user.role },
              clientUuid: dto.clientUuid,
              tags: { stage: 'batch_item' },
            });
          }
          results.push({
            index,
            clientUuid: dto.clientUuid ?? null,
            ok: false,
            error: batchError(err),
          });
        }
      }
      return {
        received: items.length,
        stored: results.filter((r) => r.ok).length,
        failed: results.filter((r) => !r.ok).length,
        results,
      };
    });
  }

  /**
   * One convert, inside the caller's transaction.
   *
   * Shared by create and createBatch so a batch can never drift from the single
   * path (the follow-up ladder and the idempotency key are the parts that matter).
   */
  private async insertOne(
    user: RequestUser,
    dto: CreateConvertDto,
    c: PoolClient,
  ): Promise<ConvertRow> {
    await assertCanAssignFollowup(c, dto.assignedFollowupUserId);
    // One statement: insert (idempotent on client_uuid) and return the joined
    // row. Reading back in a second transaction would not see the new row.
    const res = await c.query(
      `WITH inserted AS (
         INSERT INTO converts
           (full_name, phone, gender, age_range, address, decision_date, language, notes,
            consent_given, consent_timestamp, registered_by_user_id, registered_by_name,
            owner_org_unit_id, assigned_parish_id, assigned_followup_user_id, client_uuid)
         VALUES ($1,$2,$3,$4,$5,COALESCE($6::date, CURRENT_DATE),$7,$8,true,now(),$9,
                 (SELECT name FROM users WHERE id = $9),$10,$11,$12,$13)
         ON CONFLICT (client_uuid) DO UPDATE SET updated_at = now()
         RETURNING *
       )
       SELECT ${selectColumns('i')}
         FROM inserted i
         JOIN LATERAL (SELECT app_owner_unit_name(i.owner_org_unit_id) AS name) o ON o.name IS NOT NULL
         LEFT JOIN users ru ON ru.id = i.registered_by_user_id
         LEFT JOIN users fu ON fu.id = i.assigned_followup_user_id`,
      [
        dto.fullName,
        dto.phone ?? null,
        dto.gender ?? null,
        dto.ageRange ?? null,
        dto.address ?? null,
        dto.decisionDate ?? null,
        dto.language ?? 'EN',
        dto.notes ?? null,
        user.id,
        dto.ownerOrgUnitId,
        dto.assignedParishId ?? null,
        dto.assignedFollowupUserId ?? null,
        dto.clientUuid ?? null,
      ],
    );
    const row = res.rows[0] as ConvertRow;
    // Module C: the Day 1 / 3 / 7 reminders exist from the moment the convert
    // does. Scheduled inside the same transaction, so a convert can never be
    // saved without its follow-up ladder.
    if (row && this.followup) {
      await this.followup.scheduleForConvert(
        row.id,
        row.owner_org_unit_id,
        row.assigned_followup_user_id ?? user.id,
        new Date(row.decision_date),
        c,
      );
    }
    return row;
  }

  /**
   * Assign a follow-up person to a decision anywhere in the caller's subtree.
   *
   * Narrower than update(): a leader may not edit a decision owned by a unit below
   * them, but may choose who follows it up. The write goes through
   * assign_convert_followup (migration 023), which changes only that column after
   * checking both the decision and the person are in the caller's scope.
   */
  async assignFollowup(
    user: RequestUser,
    id: string,
    assigneeId: string,
  ): Promise<ConvertRow> {
    await this.db.asUser(user.id, async (c) => {
      await assertCanAssignFollowup(c, assigneeId);
      await c.query('SELECT assign_convert_followup($1::uuid, $2::uuid)', [
        id,
        assigneeId,
      ]);
    });
    return this.get(user, id);
  }

  /**
   * Update. RLS only permits rows owned by the caller's own unit (Admin: any),
   * so a leader viewing a parish below can read but not edit it.
   */
  async update(
    user: RequestUser,
    id: string,
    dto: UpdateConvertDto,
  ): Promise<ConvertRow> {
    return this.db.asUser(user.id, async (c) => {
      await assertCanAssignFollowup(c, dto.assignedFollowupUserId);
      // Pre-image first: the conflict record has to describe the row the device
      // overwrote, and by the time the UPDATE returns that row is gone.
      const before = await c.query<
        Record<string, unknown> & { version: number }
      >(`SELECT *, version FROM converts WHERE id = $1`, [id]);
      const res = await c.query(
        `WITH updated AS (
           UPDATE converts SET
             full_name = COALESCE($2, full_name),
             phone = COALESCE($3, phone),
             gender = COALESCE($4, gender),
             age_range = COALESCE($5, age_range),
             address = COALESCE($6, address),
             language = COALESCE($7, language),
             notes = COALESCE($8, notes),
             stage = COALESCE($9::convert_stage, stage),
             status = COALESCE($10::convert_status, status),
             assigned_parish_id = COALESCE($11, assigned_parish_id),
             assigned_followup_user_id = COALESCE($12, assigned_followup_user_id)
           WHERE id = $1
           RETURNING *
         )
         SELECT ${selectColumns('u')}
           FROM updated u
           JOIN LATERAL (SELECT app_owner_unit_name(u.owner_org_unit_id) AS name) o ON o.name IS NOT NULL
           LEFT JOIN users ru ON ru.id = u.registered_by_user_id
           LEFT JOIN users fu ON fu.id = u.assigned_followup_user_id`,
        [
          id,
          dto.fullName ?? null,
          dto.phone ?? null,
          dto.gender ?? null,
          dto.ageRange ?? null,
          dto.address ?? null,
          dto.language ?? null,
          dto.notes ?? null,
          dto.stage ?? null,
          dto.status ?? null,
          dto.assignedParishId ?? null,
          dto.assignedFollowupUserId ?? null,
        ],
      );
      const updated = res.rows[0] as ConvertRow | undefined;
      if (!updated)
        // Outside the caller's subtree (or no such decision): the UPDATE policy
        // matched nothing. A leader may edit their own unit and everything
        // below it; anything else is refused.
        throw new ForbiddenException(
          'That decision is outside your scope, so you cannot edit it.',
        );
      if (before.rows[0] && this.conflicts) {
        await this.conflicts.recordIfStale(c, {
          entity: 'converts',
          entityId: id,
          orgUnitId: updated.owner_org_unit_id,
          user,
          baseVersion: dto.version,
          current: before.rows[0],
          incoming: {
            full_name: dto.fullName,
            phone: dto.phone,
            gender: dto.gender,
            age_range: dto.ageRange,
            address: dto.address,
            language: dto.language,
            notes: dto.notes,
            stage: dto.stage,
            status: dto.status,
            assigned_parish_id: dto.assignedParishId,
            assigned_followup_user_id: dto.assignedFollowupUserId,
          },
          clientUuid: dto.clientUuid,
        });
      }
      return updated;
    });
  }

  /**
   * Who edited or reassigned this decision, and what changed. Admin only (the
   * controller guards it and the database policy agrees). Phone numbers are
   * masked to their last three digits before they leave the API.
   */
  async auditTrail(user: RequestUser, id: string) {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<{
        id: string;
        action: string;
        actor_user_id: string | null;
        actor_name: string | null;
        before_values: Record<string, unknown>;
        after_values: Record<string, unknown>;
        created_at: string;
      }>(
        `SELECT a.id, a.action, a.actor_user_id, u.name AS actor_name,
                a.before_values, a.after_values, a.created_at
           FROM convert_audit a
           LEFT JOIN users u ON u.id = a.actor_user_id
          WHERE a.convert_id = $1
          ORDER BY a.created_at, a.id`,
        [id],
      );
      return res.rows.map((r) => ({
        ...r,
        before_values: maskAuditValues(r.before_values),
        after_values: maskAuditValues(r.after_values),
      }));
    });
  }

  /**
   * Promote a Planted convert into the member register of the unit that owns it.
   * Only a 'Planted in Parish' convert qualifies; anything else is a 400.
   */
  async promote(user: RequestUser, id: string, dto: PromoteConvertDto) {
    return this.db.asUser(user.id, async (c) => {
      const found = await c.query<{
        id: string;
        stage: string;
        full_name: string;
        phone: string | null;
        gender: string | null;
        address: string | null;
        owner_org_unit_id: string;
      }>(
        'SELECT id, stage, full_name, phone, gender, address, owner_org_unit_id FROM converts WHERE id = $1',
        [id],
      );
      const convert = found.rows[0];
      if (!convert)
        throw new NotFoundException('Convert not found, or not in your scope.');
      if (convert.stage !== 'Planted in Parish') {
        throw new BadRequestException(
          "Only a convert marked 'Planted in Parish' can be promoted to member.",
        );
      }

      // Promotion is one-way and one-time: a second click must not duplicate the
      // person in the member register.
      const already = await c.query<{ id: string }>(
        'SELECT id FROM members WHERE promoted_from_convert_id = $1',
        [id],
      );
      if (already.rows[0]) {
        throw new BadRequestException(
          'This convert has already been promoted to a member.',
        );
      }

      const res = await c.query(
        `INSERT INTO members
           (full_name, phone, gender, address, department, marital_status,
            date_joined, org_unit_id, promoted_from_convert_id)
         VALUES ($1,$2,$3,$4,$5,$6,CURRENT_DATE,$7,$8)
         RETURNING id, full_name, org_unit_id, promoted_from_convert_id`,
        [
          convert.full_name,
          convert.phone,
          convert.gender,
          convert.address,
          dto.department ?? null,
          dto.maritalStatus ?? null,
          convert.owner_org_unit_id,
          convert.id,
        ],
      );
      return res.rows[0];
    });
  }

  /** Stage pipeline history for one convert (visibility enforced by RLS). */
  async history(user: RequestUser, id: string) {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT id, from_stage, to_stage, changed_by_user_id, created_at
           FROM stage_history WHERE convert_id = $1 ORDER BY created_at DESC`,
        [id],
      );
      return res.rows;
    });
  }
}

/**
 * Resolve the `status` filter into the array the SQL compares against.
 *
 * Default is `DEFAULT_VISIBLE_STATUSES` — everything except `'removed'`. An anonymous
 * array parameter is used rather than string interpolation so no caller value can
 * reach the SQL text.
 */
function statusFilter(
  requested: string | string[] | undefined,
): Array<(typeof CONVERT_STATUSES)[number]> {
  const fallback = [...DEFAULT_VISIBLE_STATUSES] as Array<
    (typeof CONVERT_STATUSES)[number]
  >;
  if (requested === undefined) return fallback;
  const list = Array.isArray(requested) ? requested : [requested];
  const allowed = list.filter((v): v is (typeof CONVERT_STATUSES)[number] =>
    (CONVERT_STATUSES as readonly string[]).includes(v),
  );
  // The DTO already rejects anything else; this keeps an unexpected value from
  // silently widening the filter to nothing.
  return allowed.length ? allowed : fallback;
}

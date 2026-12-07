import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';
import { FollowupService } from '../followup/followup.service';
import {
  CreateConvertDto,
  ListConvertsQuery,
  PromoteConvertDto,
  UpdateConvertDto,
} from './converts.dto';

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
  assigned_parish_id: string | null;
  assigned_followup_user_id: string | null;
  stage: string;
  status: string;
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
  ${alias}.assigned_parish_id, ${alias}.assigned_followup_user_id,
  ${alias}.stage, ${alias}.status, ${alias}.created_at, ${alias}.updated_at
`;

@Injectable()
export class ConvertsService {
  constructor(
    private readonly db: DbService,
    // Optional so the unit tests can construct the service without a follow-up
    // module; the running app always injects it (see ConvertsModule).
    private readonly followup?: FollowupService,
  ) {}

  async list(user: RequestUser, query: ListConvertsQuery) {
    const page = Math.max(1, Number(query.page) || 1);
    const pageSize = Math.min(200, Math.max(1, Number(query.pageSize) || 25));
    const offset = (page - 1) * pageSize;

    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT ${selectColumns('c')}
           FROM converts c
           JOIN org_units o ON o.id = c.owner_org_unit_id
          WHERE ($1::uuid IS NULL OR c.owner_org_unit_id = $1::uuid)
            AND ($2::convert_stage IS NULL OR c.stage = $2::convert_stage)
            AND ($3::text IS NULL OR c.full_name ILIKE '%' || $3 || '%' OR c.phone ILIKE '%' || $3 || '%')
          ORDER BY c.created_at DESC
          LIMIT $4 OFFSET $5`,
        [
          query.unitId ?? null,
          query.stage ?? null,
          query.search ?? null,
          pageSize,
          offset,
        ],
      );
      const total = await c.query<{ count: string }>(
        `SELECT count(*)::text AS count
           FROM converts c
          WHERE ($1::uuid IS NULL OR c.owner_org_unit_id = $1::uuid)
            AND ($2::convert_stage IS NULL OR c.stage = $2::convert_stage)
            AND ($3::text IS NULL OR c.full_name ILIKE '%' || $3 || '%' OR c.phone ILIKE '%' || $3 || '%')`,
        [query.unitId ?? null, query.stage ?? null, query.search ?? null],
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
        `SELECT ${selectColumns('c')} FROM converts c JOIN org_units o ON o.id = c.owner_org_unit_id WHERE c.id = $1`,
        [id],
      );
      if (!res.rows[0])
        throw new NotFoundException('Convert not found, or not in your scope.');
      return res.rows[0] as ConvertRow;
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
    return this.db.asUser(user.id, async (c) => {
      // One statement: insert (idempotent on client_uuid) and return the joined
      // row. Reading back in a second transaction would not see the new row.
      const res = await c.query(
        `WITH inserted AS (
           INSERT INTO converts
             (full_name, phone, gender, age_range, address, decision_date, language, notes,
              consent_given, consent_timestamp, registered_by_user_id, owner_org_unit_id,
              assigned_parish_id, assigned_followup_user_id, client_uuid)
           VALUES ($1,$2,$3,$4,$5,COALESCE($6::date, CURRENT_DATE),$7,$8,true,now(),$9,$10,$11,$12,$13)
           ON CONFLICT (client_uuid) DO UPDATE SET updated_at = now()
           RETURNING *
         )
         SELECT ${selectColumns('i')}
           FROM inserted i
           JOIN org_units o ON o.id = i.owner_org_unit_id`,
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
    });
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
           JOIN org_units o ON o.id = u.owner_org_unit_id`,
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
      if (!res.rows[0])
        throw new NotFoundException(
          'Convert not found, or not editable by you.',
        );
      return res.rows[0] as ConvertRow;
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

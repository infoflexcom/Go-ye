import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AuditService } from '../common/audit.service';
import { ConflictsService } from '../common/conflicts.service';
import { DbService, RequestUser } from '../db/db.service';
import { MemberModel } from '../common/api-models';
import { maskAuditValues } from '../common/mask';
import {
  CreateMemberDto,
  ListMembersQuery,
  UpdateMemberDto,
} from './members.dto';

@Injectable()
export class MembersService {
  constructor(
    private readonly db: DbService,
    // Records an overwritten edit (Phase 4.2); optional for the unit tests.
    private readonly conflicts?: ConflictsService,
    // Read/write audit of personal data (Phase 4.4); optional for unit tests.
    private readonly audit?: AuditService,
  ) {}

  async list(user: RequestUser, query: ListMembersQuery) {
    const page = Math.max(1, Number(query.page) || 1);
    const pageSize = Math.min(200, Math.max(1, Number(query.pageSize) || 25));
    const offset = (page - 1) * pageSize;

    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT m.*, o.name AS unit_name
           FROM members m JOIN org_units o ON o.id = m.org_unit_id
          WHERE ($1::uuid IS NULL OR m.org_unit_id = $1::uuid)
            AND ($2::text IS NULL OR m.full_name ILIKE '%' || $2 || '%' OR m.phone ILIKE '%' || $2 || '%')
          ORDER BY m.created_at DESC
          LIMIT $3 OFFSET $4`,
        [query.unitId ?? null, query.search ?? null, pageSize, offset],
      );
      const total = await c.query<{ count: string }>(
        `SELECT count(*)::text AS count FROM members m
          WHERE ($1::uuid IS NULL OR m.org_unit_id = $1::uuid)
            AND ($2::text IS NULL OR m.full_name ILIKE '%' || $2 || '%' OR m.phone ILIKE '%' || $2 || '%')`,
        [query.unitId ?? null, query.search ?? null],
      );
      return {
        data: res.rows,
        page,
        pageSize,
        total: Number(total.rows[0]?.count ?? 0),
      };
    });
  }

  async get(user: RequestUser, id: string) {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query('SELECT * FROM members WHERE id = $1', [id]);
      if (!res.rows[0])
        throw new NotFoundException('Member not found, or not in your scope.');
      const row = res.rows[0];
      await this.audit?.recordIn(c, {
        actorUserId: user.id,
        action: 'view_member',
        entity: 'members',
        entityId: id,
        details: { unitId: row.org_unit_id },
      });
      return row;
    });
  }

  /**
   * Duplicate phone is a WARNING, never a block: the spec asks for better data
   * quality without stopping a parish clerk from registering someone. The id of
   * the member who already has that number rides back on the created row so the
   * client can show "already registered at Grace Parish" in place.
   */
  async create(
    user: RequestUser,
    dto: CreateMemberDto | ImportMemberRow,
    clientUuid?: string,
  ): Promise<MemberModel & { duplicate_phone_of?: string | null }> {
    return this.db.asUser(user.id, async (c) => {
      let duplicateOf: string | null = null;
      if (dto.phone) {
        const dup = await c.query<{ id: string }>(
          'SELECT id FROM members WHERE phone = $1 LIMIT 1',
          [dto.phone],
        );
        duplicateOf = dup.rows[0]?.id ?? null;
      }

      const res = await c.query(
        `INSERT INTO members
           (full_name, phone, email, gender, date_of_birth, address, marital_status,
            department, date_joined, org_unit_id, client_uuid)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,COALESCE($9::date, CURRENT_DATE),$10,$11)
         ON CONFLICT (client_uuid) DO UPDATE SET updated_at = now()
         RETURNING id, full_name, phone, email, gender, date_of_birth, address,
                   marital_status, department, date_joined, org_unit_id, is_active,
                   version, created_at`,
        [
          dto.fullName,
          dto.phone ?? null,
          dto.email ?? null,
          dto.gender ?? null,
          dto.dateOfBirth ?? null,
          dto.address ?? null,
          dto.maritalStatus ?? null,
          dto.department ?? null,
          dto.dateJoined ?? null,
          dto.orgUnitId,
          clientUuid ?? ('clientUuid' in dto ? dto.clientUuid : null) ?? null,
        ],
      );
      return {
        ...(res.rows[0] as MemberModel),
        duplicate_phone_of: duplicateOf,
      };
    });
  }

  /**
   * CSV import for the register.
   *
   * Rows are validated one by one and reported individually: a single bad line
   * must not reject a 500-row file a parish clerk typed from a paper register.
   * Duplicate phones are counted as warnings, matching the single-add rule.
   */
  async importCsv(user: RequestUser, csv: string): Promise<ImportResult> {
    const rows = parseCsv(csv);
    if (rows.length === 0) {
      throw new BadRequestException('The file has no data rows.');
    }
    const { header, records } = rows[0];
    const missing = REQUIRED_IMPORT_COLUMNS.filter((c) => !header.includes(c));
    if (missing.length > 0) {
      throw new BadRequestException(
        `Missing column(s): ${missing.join(', ')}. Expected: ${IMPORT_HEADER.join(',')}`,
      );
    }

    const created: Array<{ row: number; id: string; warning?: string }> = [];
    const errors: Array<{ row: number; message: string }> = [];
    let duplicates = 0;

    for (let i = 0; i < records.length; i++) {
      const record = records[i];
      const line = i + 2; // +1 header, +1 to be 1-based for humans
      const fullName = (record.full_name ?? record.fullName ?? '').trim();
      const orgUnitId = (record.org_unit_id ?? record.orgUnitId ?? '').trim();
      if (!fullName) {
        errors.push({ row: line, message: 'full_name is empty' });
        continue;
      }
      if (!orgUnitId || !UUID_RE.test(orgUnitId)) {
        errors.push({ row: line, message: 'org_unit_id must be a UUID' });
        continue;
      }
      try {
        const member = await this.create(user, {
          fullName,
          phone: blankToUndefined(record.phone),
          email: blankToUndefined(record.email),
          gender: blankToUndefined(record.gender),
          dateOfBirth: blankToUndefined(record.date_of_birth),
          address: blankToUndefined(record.address),
          maritalStatus: blankToUndefined(record.marital_status),
          department: blankToUndefined(record.department),
          dateJoined: blankToUndefined(record.date_joined),
          orgUnitId,
        });
        if (member.duplicate_phone_of) duplicates++;
        created.push({
          row: line,
          id: member.id,
          warning: member.duplicate_phone_of
            ? 'another member already has this phone number'
            : undefined,
        });
      } catch (err) {
        errors.push({ row: line, message: (err as Error).message });
      }
    }

    return { created: created.length, duplicates, rows: created, errors };
  }

  /** CSV export of the register, scoped by RLS to what the caller may see. */
  async exportCsv(user: RequestUser, unitId?: string): Promise<string> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<Record<string, unknown>>(
        `SELECT m.full_name, m.phone, m.email, m.gender, m.date_of_birth,
                m.address, m.marital_status, m.department, m.date_joined,
                m.is_active, m.org_unit_id, o.name AS unit_name
           FROM members m JOIN org_units o ON o.id = m.org_unit_id
          WHERE ($1::uuid IS NULL OR m.org_unit_id = $1::uuid)
          ORDER BY o.path, m.full_name`,
        [unitId ?? null],
      );
      const header = [
        'full_name',
        'phone',
        'email',
        'gender',
        'date_of_birth',
        'address',
        'marital_status',
        'department',
        'date_joined',
        'is_active',
        'org_unit_id',
        'unit_name',
      ];
      const lines = [header.join(',')];
      for (const row of res.rows) {
        lines.push(header.map((key) => csvCell(row[key])).join(','));
      }
      return `\uFEFF${lines.join('\r\n')}\r\n`;
    });
  }

  /**
   * Who edited this member, and what changed. Admin only; phone numbers are
   * masked to their last three digits.
   */
  async auditTrail(user: RequestUser, id: string) {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<{
        id: number;
        action: string;
        actor_user_id: string | null;
        actor_name: string | null;
        before_values: Record<string, unknown>;
        after_values: Record<string, unknown>;
        created_at: string;
      }>(
        `SELECT a.id, a.action, a.actor_user_id, u.name AS actor_name,
                a.before_values, a.after_values, a.created_at
           FROM member_audit a
           LEFT JOIN users u ON u.id = a.actor_user_id
          WHERE a.member_id = $1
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

  async update(user: RequestUser, id: string, dto: UpdateMemberDto) {
    return this.db.asUser(user.id, async (c) => {
      // Pre-image for the conflict record (Phase 4.2), same reason as converts:
      // after the UPDATE the overwritten values no longer exist.
      const before = await c.query<
        Record<string, unknown> & { version: number }
      >(`SELECT *, version FROM members WHERE id = $1`, [id]);
      const res = await c.query(
        `UPDATE members SET
           full_name = COALESCE($2, full_name),
           phone = COALESCE($3, phone),
           email = COALESCE($4, email),
           gender = COALESCE($5, gender),
           address = COALESCE($6, address),
           marital_status = COALESCE($7, marital_status),
           department = COALESCE($8, department),
           is_active = COALESCE($9, is_active)
         WHERE id = $1
         RETURNING *`,
        [
          id,
          dto.fullName ?? null,
          dto.phone ?? null,
          dto.email ?? null,
          dto.gender ?? null,
          dto.address ?? null,
          dto.maritalStatus ?? null,
          dto.department ?? null,
          dto.isActive ?? null,
        ],
      );
      const updated = res.rows[0];
      if (!updated)
        // Outside the caller's subtree (or no such member): the UPDATE policy
        // matched nothing. Leaders edit their own unit and everything below it.
        throw new ForbiddenException(
          'That member is outside your scope, so you cannot edit them.',
        );
      if (before.rows[0] && this.conflicts) {
        await this.conflicts.recordIfStale(c, {
          entity: 'members',
          entityId: id,
          orgUnitId: updated.org_unit_id,
          user,
          baseVersion: dto.version,
          current: before.rows[0],
          incoming: {
            full_name: dto.fullName,
            phone: dto.phone,
            email: dto.email,
            gender: dto.gender,
            address: dto.address,
            marital_status: dto.maritalStatus,
            department: dto.department,
            is_active: dto.isActive,
          },
          clientUuid: dto.clientUuid,
        });
      }
      return updated;
    });
  }
}

export interface ImportMemberRow {
  fullName: string;
  phone?: string;
  email?: string;
  gender?: string;
  dateOfBirth?: string;
  address?: string;
  maritalStatus?: string;
  department?: string;
  dateJoined?: string;
  orgUnitId: string;
  clientUuid?: string;
}

export interface ImportResult {
  created: number;
  duplicates: number;
  rows: Array<{ row: number; id: string; warning?: string }>;
  errors: Array<{ row: number; message: string }>;
}

export const IMPORT_HEADER = [
  'full_name',
  'phone',
  'email',
  'gender',
  'date_of_birth',
  'address',
  'marital_status',
  'department',
  'date_joined',
  'org_unit_id',
];
const REQUIRED_IMPORT_COLUMNS = ['full_name', 'org_unit_id'];
const UUID_RE =
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

const blankToUndefined = (value?: string): string | undefined =>
  value && value.trim() !== '' ? value.trim() : undefined;

function csvCell(value: unknown): string {
  const text = value === null || value === undefined ? '' : String(value);
  return /[",\n\r]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
}

/**
 * Minimal RFC 4180 reader: double quotes, escaped quotes, embedded newlines and
 * CRLF. Deliberately hand-written — the file comes from Excel and the parsing
 * rules are 30 lines, so a dependency would buy nothing.
 */
export function parseCsv(
  text: string,
): Array<{ header: string[]; records: Array<Record<string, string>> }> {
  const rows: string[][] = [];
  let row: string[] = [];
  let cell = '';
  let inQuotes = false;
  const src = text.replace(/^\uFEFF/, '');
  for (let i = 0; i < src.length; i++) {
    const ch = src[i];
    if (inQuotes) {
      if (ch === '"') {
        if (src[i + 1] === '"') {
          cell += '"';
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell += ch;
      }
      continue;
    }
    if (ch === '"') {
      inQuotes = true;
    } else if (ch === ',') {
      row.push(cell);
      cell = '';
    } else if (ch === '\n') {
      row.push(cell);
      rows.push(row);
      row = [];
      cell = '';
    } else if (ch !== '\r') {
      cell += ch;
    }
  }
  if (cell !== '' || row.length > 0) {
    row.push(cell);
    rows.push(row);
  }
  const cleaned = rows.filter((r) => r.some((c) => c.trim() !== ''));
  if (cleaned.length === 0) return [];
  // Excel omits trailing empty cells, so a hand-typed register has short rows.
  // Pad to the header width instead of shifting every later column left.
  const header = cleaned[0].map((h) => h.trim().toLowerCase());
  for (const r of cleaned.slice(1)) {
    while (r.length < header.length) r.push('');
  }
  const records = cleaned.slice(1).map((r) => {
    const record: Record<string, string> = {};
    header.forEach((key, idx) => {
      record[key] = r[idx] ?? '';
    });
    return record;
  });
  return [{ header, records }];
}

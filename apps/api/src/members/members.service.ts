import { Injectable, NotFoundException } from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';
import {
  CreateMemberDto,
  ListMembersQuery,
  UpdateMemberDto,
} from './members.dto';

@Injectable()
export class MembersService {
  constructor(private readonly db: DbService) {}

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
      return res.rows[0];
    });
  }

  /**
   * Duplicate phone is a WARNING, never a block: the spec asks for better data
   * quality without stopping a parish clerk from registering someone.
   */
  async create(user: RequestUser, dto: CreateMemberDto) {
    return this.db.asUser(user.id, async (c) => {
      let warning: string | undefined;
      if (dto.phone) {
        const dup = await c.query<{ id: string }>(
          'SELECT id FROM members WHERE phone = $1 LIMIT 1',
          [dto.phone],
        );
        if (dup.rows[0])
          warning = 'Another member already has this phone number.';
      }

      const res = await c.query(
        `INSERT INTO members
           (full_name, phone, email, gender, date_of_birth, address, marital_status,
            department, date_joined, org_unit_id, client_uuid)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,COALESCE($9::date, CURRENT_DATE),$10,$11)
         ON CONFLICT (client_uuid) DO UPDATE SET updated_at = now()
         RETURNING *`,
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
          dto.clientUuid ?? null,
        ],
      );
      return { ...res.rows[0], warning };
    });
  }

  async update(user: RequestUser, id: string, dto: UpdateMemberDto) {
    return this.db.asUser(user.id, async (c) => {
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
      if (!res.rows[0])
        throw new NotFoundException(
          'Member not found, or not editable by you.',
        );
      return res.rows[0];
    });
  }
}

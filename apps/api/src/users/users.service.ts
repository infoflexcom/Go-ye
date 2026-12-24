import {
  BadRequestException,
  Injectable,
  NotFoundException,
  Optional,
} from '@nestjs/common';
import * as bcrypt from 'bcryptjs';
import { AuditService } from '../common/audit.service';
import { DbService, RequestUser } from '../db/db.service';
import { CreateUserDto, ListUsersQuery, UpdateUserDto } from './users.dto';

/**
 * Column list, parameterised by alias. Reusing one string with
 * `.replace('u.', 'i.')` broke CTE read-backs ("missing FROM-clause entry for
 * u"), so the alias is always explicit.
 */
const publicFields = (alias: string) => `
  ${alias}.id, ${alias}.name, ${alias}.phone, ${alias}.email, ${alias}.role,
  ${alias}.org_unit_id, ${alias}.language, ${alias}.is_active,
  ${alias}.last_login_at, ${alias}.created_at
`;

@Injectable()
export class UsersService {
  constructor(
    private readonly db: DbService,
    @Optional() private readonly audit?: AuditService,
  ) {}

  async list(user: RequestUser, query: ListUsersQuery) {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT ${publicFields('u')} FROM users u
          WHERE ($1::uuid IS NULL OR u.org_unit_id = $1::uuid)
            AND ($2::user_role IS NULL OR u.role = $2::user_role)
          ORDER BY u.name`,
        [query.unitId ?? null, query.role ?? null],
      );
      return res.rows;
    });
  }

  async get(user: RequestUser, id: string) {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT ${publicFields('u')} FROM users u WHERE u.id = $1`,
        [id],
      );
      if (!res.rows[0])
        throw new NotFoundException('User not found, or not in your scope.');
      return res.rows[0];
    });
  }

  async create(user: RequestUser, dto: CreateUserDto) {
    // The database enforces "Admin has no unit, everyone else has one"; checking
    // here as well turns a 500 into a clear 400.
    if (dto.role === 'ADMIN' && dto.orgUnitId) {
      throw new BadRequestException('Admin accounts have no org unit.');
    }
    if (dto.role !== 'ADMIN' && !dto.orgUnitId) {
      throw new BadRequestException(
        'A non-admin user must belong to an org unit.',
      );
    }
    if (!dto.phone && !dto.email) {
      throw new BadRequestException(
        'Provide a phone (OTP login) or an email (password login).',
      );
    }

    const passwordHash = dto.password
      ? await bcrypt.hash(dto.password, 12)
      : null;

    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `WITH inserted AS (
           INSERT INTO users (name, phone, email, role, org_unit_id, language, password_hash)
           VALUES ($1,$2,$3,$4,$5,COALESCE($6,'EN'),$7)
           RETURNING *
         )
         SELECT ${publicFields('i')} FROM inserted i`,
        [
          dto.name,
          dto.phone ?? null,
          dto.email ?? null,
          dto.role,
          dto.orgUnitId ?? null,
          dto.language ?? null,
          passwordHash,
        ],
      );
      return res.rows[0];
    });
  }

  async update(user: RequestUser, id: string, dto: UpdateUserDto) {
    const passwordHash = dto.password
      ? await bcrypt.hash(dto.password, 12)
      : null;
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `UPDATE users SET
           name = COALESCE($2, name),
           phone = COALESCE($3, phone),
           email = COALESCE($4, email),
           role = COALESCE($5::user_role, role),
           org_unit_id = CASE WHEN $6::uuid IS NULL THEN org_unit_id ELSE $6::uuid END,
           language = COALESCE($7, language),
           is_active = COALESCE($8, is_active),
           password_hash = COALESCE($9, password_hash)
         WHERE id = $1
         RETURNING id`,
        [
          id,
          dto.name ?? null,
          dto.phone ?? null,
          dto.email ?? null,
          dto.role ?? null,
          dto.orgUnitId ?? null,
          dto.language ?? null,
          dto.isActive ?? null,
          passwordHash,
        ],
      );
      if (!res.rows[0]) throw new NotFoundException('User not found.');
      const row = await c.query(
        `SELECT ${publicFields('u')} FROM users u WHERE u.id = $1`,
        [id],
      );
      // A role change or a password reset is the most consequential write on a
      // user record, so it is named in the trail even though `details` carries
      // only which fields moved — never the new values.
      await this.audit?.recordIn(c, {
        actorUserId: user.id,
        action: dto.role ? 'role_changed' : 'edit_member',
        entity: 'users',
        entityId: id,
        details: {
          fields: Object.keys(dto).filter((k) => k !== 'password'),
          passwordReset: Boolean(dto.password),
        },
      });
      return row.rows[0];
    });
  }
}

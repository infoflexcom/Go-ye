import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';
import { forbidden } from '../common/errors';
import { CreateOrgUnitDto, OrgLevel, UpdateOrgUnitDto } from './org-units.dto';

export interface OrgUnitRow {
  id: string;
  parent_id: string | null;
  level: OrgLevel;
  name: string;
  code: string | null;
  path: string;
  address: string | null;
  lat: number | null;
  lng: number | null;
  leader_name: string | null;
  leader_phone: string | null;
  leader_user_id: string | null;
  is_active: boolean;
}

/** Hierarchy is strictly top-down: each level sits exactly one below the last. */
const LEVELS: OrgLevel[] = [
  'country',
  'region',
  'province',
  'zone',
  'area',
  'parish',
];

const levelIndex = (level: string): number => LEVELS.indexOf(level as OrgLevel);

/**
 * The database enforces the same rule (trigger + constraint); checking here first
 * turns a 400 from Postgres into a message a parish clerk can act on, and stops
 * the write before it touches the transaction.
 */
const userIsAdmin = (user: RequestUser): boolean => user.role === 'ADMIN';

function assertChildLevel(childLevel: OrgLevel, parentLevel: string): void {
  if (levelIndex(childLevel) !== levelIndex(parentLevel) + 1) {
    throw new BadRequestException(
      `A ${childLevel} must be exactly one level below its parent, and a ` +
        `${parentLevel} is not its parent.`,
    );
  }
}

const SELECT_COLUMNS = `
  id, parent_id, level, name, code, path::text AS path, address, lat, lng,
  leader_name, leader_phone, leader_user_id, is_active
`;

@Injectable()
export class OrgUnitsService {
  constructor(private readonly db: DbService) {}

  /**
   * Visibility is enforced by RLS, so this returns exactly the caller's subtree
   * (Admin: everything). Passing `level` narrows it for drill-down screens.
   */
  async list(
    user: RequestUser,
    level?: OrgLevel,
    parentId?: string,
  ): Promise<OrgUnitRow[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT ${SELECT_COLUMNS}
           FROM org_units
          WHERE ($1::org_level IS NULL OR level = $1::org_level)
            AND ($2::uuid IS NULL OR parent_id = $2::uuid)
          ORDER BY path`,
        [level ?? null, parentId ?? null],
      );
      return res.rows as OrgUnitRow[];
    });
  }

  async get(user: RequestUser, id: string): Promise<OrgUnitRow> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT ${SELECT_COLUMNS} FROM org_units WHERE id = $1`,
        [id],
      );
      if (!res.rows[0])
        throw new NotFoundException(
          'Org unit not found, or not in your scope.',
        );
      return res.rows[0] as OrgUnitRow;
    });
  }

  /** Directly-owned counts plus subtree totals for one unit. */
  async stats(user: RequestUser, id: string) {
    return this.db.asUser(user.id, async (c) => {
      const unit = await c.query('SELECT id FROM org_units WHERE id = $1', [
        id,
      ]);
      if (!unit.rows[0])
        throw new NotFoundException(
          'Org unit not found, or not in your scope.',
        );

      const res = await c.query(
        `SELECT o.id AS unit_id, o.level, o.name, o.path::text AS path,
                s.direct_converts, s.total_converts, s.direct_members, s.total_members, s.by_stage
           FROM org_units o
           LEFT JOIN unit_stats s ON s.unit_id = o.id
          WHERE o.id = $1`,
        [id],
      );
      return res.rows[0];
    });
  }

  async create(user: RequestUser, dto: CreateOrgUnitDto): Promise<OrgUnitRow> {
    // Admin anywhere; a leader only directly beneath a unit they lead. Both
    // checks exist so the failure is a clean 403 rather than a raw RLS error,
    // and the policy in 008_unit_leaders.sql enforces the same rule underneath.
    return this.db.asUser(user.id, async (c) => {
      if (!dto.parentId && dto.level !== 'country') {
        throw new BadRequestException(
          'Only a country can be created without a parent.',
        );
      }
      if (dto.parentId) {
        const parent = await c.query<{ level: string }>(
          'SELECT level FROM org_units WHERE id = $1',
          [dto.parentId],
        );
        if (!parent.rows[0])
          throw new BadRequestException('Parent unit not found.');
        assertChildLevel(dto.level, parent.rows[0].level);
      }
      if (!userIsAdmin(user)) {
        const ledId = await this.ledUnitId(user.id);
        if (!ledId) {
          forbidden('Only Admin, or the leader of a unit, may create a unit.');
        }
        if (dto.parentId !== ledId) {
          forbidden(
            'You may only create the level directly beneath your own unit.',
          );
        }
      }

      const res = await c.query(
        `INSERT INTO org_units
           (parent_id, level, name, code, address, lat, lng, leader_name, leader_phone,
            leader_user_id)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10)
         RETURNING ${SELECT_COLUMNS}`,
        [
          dto.parentId ?? null,
          dto.level,
          dto.name,
          dto.code ?? null,
          dto.address ?? null,
          dto.lat ?? null,
          dto.lng ?? null,
          dto.leaderName ?? null,
          dto.leaderPhone ?? null,
          dto.leaderUserId ?? null,
        ],
      );
      return res.rows[0] as OrgUnitRow;
    });
  }

  async update(
    user: RequestUser,
    id: string,
    dto: UpdateOrgUnitDto,
  ): Promise<OrgUnitRow> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `UPDATE org_units SET
           name = COALESCE($2, name),
           code = COALESCE($3, code),
           address = COALESCE($4, address),
           lat = COALESCE($5, lat),
           lng = COALESCE($6, lng),
           leader_name = COALESCE($7, leader_name),
           leader_phone = COALESCE($8, leader_phone),
           is_active = COALESCE($9, is_active),
           leader_user_id = COALESCE($10, leader_user_id)
         WHERE id = $1
         RETURNING ${SELECT_COLUMNS}`,
        [
          id,
          dto.name ?? null,
          dto.code ?? null,
          dto.address ?? null,
          dto.lat ?? null,
          dto.lng ?? null,
          dto.leaderName ?? null,
          dto.leaderPhone ?? null,
          dto.isActive ?? null,
          dto.leaderUserId ?? null,
        ],
      );
      if (!res.rows[0]) throw new NotFoundException('Org unit not found.');
      return res.rows[0] as OrgUnitRow;
    });
  }

  /**
   * Move a unit under a new parent. The database rewrites the whole subtree's
   * ltree paths and refreshes roll-ups in the same transaction, so visibility
   * and every dashboard change immediately (hierarchy test 9).
   */
  async move(
    user: RequestUser,
    id: string,
    parentId: string | null,
  ): Promise<OrgUnitRow> {
    return this.db.asUser(user.id, async (c) => {
      const current = await c.query<{ level: OrgLevel; path: string }>(
        'SELECT level, path::text AS path FROM org_units WHERE id = $1',
        [id],
      );
      if (!current.rows[0]) throw new NotFoundException('Org unit not found.');
      if (current.rows[0].level === 'country') {
        throw new BadRequestException(
          'A country is a root unit and cannot be moved.',
        );
      }
      if (parentId === id) {
        throw new BadRequestException('A unit cannot be its own parent.');
      }

      if (parentId) {
        const parent = await c.query<{ level: string; path: string }>(
          'SELECT level, path::text AS path FROM org_units WHERE id = $1',
          [parentId],
        );
        if (!parent.rows[0])
          throw new BadRequestException('New parent not found.');
        assertChildLevel(current.rows[0].level, parent.rows[0].level);
        // Moving a unit under its own descendant would detach the subtree from
        // the tree; ltree cannot express the resulting cycle.
        if (parent.rows[0].path.startsWith(`${current.rows[0].path}.`)) {
          throw new BadRequestException(
            'A unit cannot be moved under its own descendant.',
          );
        }
      } else {
        // A country is the only root; it can never be detached (checked above).
        throw new BadRequestException('Only a country can be a root unit.');
      }

      const res = await c.query(
        `UPDATE org_units SET parent_id = $2 WHERE id = $1 RETURNING ${SELECT_COLUMNS}`,
        [id, parentId],
      );
      return res.rows[0] as OrgUnitRow;
    });
  }

  /** The unit this user leads, if any (see LeaderLookup). */
  private async ledUnitId(userId: string): Promise<string | null> {
    return this.db.asSystem(async (c) => {
      const res = await c.query<{ id: string }>(
        'SELECT id FROM org_units WHERE leader_user_id = $1 LIMIT 1',
        [userId],
      );
      return res.rows[0]?.id ?? null;
    });
  }

  /** Children of a unit, for the drill-down tree. */
  async children(user: RequestUser, id: string): Promise<OrgUnitRow[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query(
        `SELECT ${SELECT_COLUMNS} FROM org_units WHERE parent_id = $1 ORDER BY name`,
        [id],
      );
      return res.rows as OrgUnitRow[];
    });
  }
}

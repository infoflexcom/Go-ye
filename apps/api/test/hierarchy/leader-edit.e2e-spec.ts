/**
 * LEADER EDIT AND REASSIGN against real Postgres (migration 024).
 *
 * Each level's admin (parish pastor, area, zone, province, region, country
 * leader, and Admin) may edit and reassign a convert whose unit is their own or
 * below. Never a sibling, never a parent. Soul winners and follow-up workers keep
 * their own unit's converts but may not reassign. Proven as the non-superuser
 * app role, with the API and with direct SQL:
 *   * each leader edits a convert at their own level and at every level below;
 *   * a sibling's or a parent's convert is refused with 403;
 *   * a parish reassignment must land inside the leader's subtree;
 *   * soul winners and follow-up workers cannot reassign;
 *   * every edit and reassignment writes an audit row (who, before, after);
 *   * reassigning to another parish leaves the roll-up totals unchanged.
 */
import { INestApplication } from '@nestjs/common';
import { Client } from 'pg';
import request from 'supertest';
import { createApp } from '../../src/app.module.app';
import { buildFixture } from './fixture';
import {
  ADMIN_DATABASE_URL,
  auth,
  Ctx,
  Fixture,
  login,
  makeCtx,
} from './helpers';

jest.setTimeout(180_000);

describe('Leader edit and reassign (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  const tok: Record<string, string> = {};

  const http = () => request(app.getHttpServer());

  const unitId = (key: string): string => {
    for (const byKey of Object.values(fixture.units)) {
      if (byKey[key]) return byKey[key].id;
    }
    throw new Error(`no fixture unit ${key}`);
  };
  const userId = (key: string): string => fixture.users[key].id;

  /** One convert per unit, registered by Admin (who may write anywhere). */
  const convertIn: Record<string, string> = {};
  const LEVEL_UNITS = [
    'A',
    'A1',
    'A1P1',
    'A1P1Z1',
    'A1P1Z1A1',
    'A1P1Z1A1PA1',
    'A1P1Z1A1PA2',
    'B',
    'B1',
  ];

  async function appRoleQuery<T = unknown>(
    userKey: string,
    sql: string,
    params: unknown[],
  ): Promise<{ rows: T[] }> {
    const app = new Client({
      connectionString: process.env.DATABASE_URL as string,
    });
    await app.connect();
    try {
      await app.query('BEGIN');
      await app.query("SELECT set_config('app.user_id', $1, true)", [
        userId(userKey),
      ]);
      const res = await app.query(sql, params);
      await app.query('COMMIT');
      return { rows: res.rows as T[] };
    } catch (e) {
      await app.query('ROLLBACK').catch(() => undefined);
      throw e;
    } finally {
      await app.end();
    }
  }

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    const built = await buildFixture(db);
    fixture = { admin: built.admin, units: built.units, users: built.users };

    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);

    for (const who of [
      'admin',
      'countryA',
      'countryB',
      'regionA1',
      'provinceA1',
      'zoneA1',
      'areaA1',
      'parish1',
      'parish2',
      'soulWinner1',
      'followup1',
    ] as const) {
      tok[who] = await login(ctx, who);
    }

    for (const key of LEVEL_UNITS) {
      const res = await http()
        .post('/converts')
        .set(auth(tok.admin))
        .send({
          fullName: `Decision in ${key}`,
          ownerOrgUnitId: unitId(key),
          consentGiven: true,
          decisionDate: '2026-12-01',
        })
        .expect(201);
      convertIn[key] = res.body.id as string;
    }
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  describe('each level edits its own convert and every convert below it', () => {
    const levels: Array<[string, string[]]> = [
      [
        'countryA',
        ['A', 'A1', 'A1P1', 'A1P1Z1', 'A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2'],
      ],
      [
        'regionA1',
        ['A1', 'A1P1', 'A1P1Z1', 'A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2'],
      ],
      [
        'provinceA1',
        ['A1P1', 'A1P1Z1', 'A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2'],
      ],
      ['zoneA1', ['A1P1Z1', 'A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2']],
      ['areaA1', ['A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2']],
      ['parish1', ['A1P1Z1A1PA1']],
    ];
    for (const [who, units] of levels) {
      it(`${who} may edit a convert in each unit it covers`, async () => {
        for (const key of units) {
          await http()
            .patch(`/converts/${convertIn[key]}`)
            .set(auth(tok[who]))
            .send({ notes: `edited by ${who}` })
            .expect(200);
        }
      });
    }
  });

  describe('nothing outside the subtree (403)', () => {
    it('a country leader cannot edit another country', async () => {
      await http()
        .patch(`/converts/${convertIn['B']}`)
        .set(auth(tok.countryA))
        .send({ notes: 'not mine' })
        .expect(403);
    });

    it('a parish pastor cannot edit a sibling parish', async () => {
      await http()
        .patch(`/converts/${convertIn['A1P1Z1A1PA2']}`)
        .set(auth(tok.parish1))
        .send({ notes: 'sibling' })
        .expect(403);
    });

    it('an area leader cannot edit a convert above it (its zone)', async () => {
      await http()
        .patch(`/converts/${convertIn['A1P1Z1']}`)
        .set(auth(tok.areaA1))
        .send({ notes: 'above' })
        .expect(403);
    });

    it('the database refuses an out-of-subtree edit even if the API check were skipped', async () => {
      const res = await appRoleQuery(
        'parish1',
        'UPDATE converts SET notes = $2 WHERE id = $1 RETURNING id',
        [convertIn['A1P1Z1A1PA2'], 'sneaked'],
      );
      expect(res.rows).toHaveLength(0);
    });
  });

  describe('reassignment', () => {
    it('an area leader moves a decision to a parish in its subtree', async () => {
      const res = await http()
        .patch(`/converts/${convertIn['A1P1Z1A1PA1']}`)
        .set(auth(tok.areaA1))
        .send({ assignedParishId: unitId('A1P1Z1A1PA2') })
        .expect(200);
      expect(res.body.assigned_parish_id).toBe(unitId('A1P1Z1A1PA2'));
    });

    it('a parish outside the leader subtree is refused', async () => {
      const res = await http()
        .patch(`/converts/${convertIn['A1P1Z1A1PA1']}`)
        .set(auth(tok.areaA1))
        .send({ assignedParishId: unitId('B1') })
        .expect(403);
      expect(res.body.message).toMatch(/outside your scope/i);
    });

    it('a sibling parish under another zone is refused by the database too', async () => {
      await expect(
        appRoleQuery(
          'areaA1',
          'UPDATE converts SET assigned_parish_id = $2 WHERE id = $1',
          [convertIn['A1P1Z1A1PA1'], unitId('B1')],
        ),
      ).rejects.toMatchObject({ code: '42501' });
    });

    it('a soul winner cannot reassign a decision to another parish', async () => {
      await http()
        .patch(`/converts/${convertIn['A1P1Z1A1PA1']}`)
        .set(auth(tok.soulWinner1))
        .send({ assignedParishId: unitId('A1P1Z1A1PA1') })
        .expect(403);
    });

    it('a follow-up worker cannot reassign a decision to another parish', async () => {
      await http()
        .patch(`/converts/${convertIn['A1P1Z1A1PA1']}`)
        .set(auth(tok.followup1))
        .send({ assignedParishId: unitId('A1P1Z1A1PA1') })
        .expect(403);
    });

    it('Admin may reassign to any parish', async () => {
      await http()
        .patch(`/converts/${convertIn['A1P1Z1A1PA1']}`)
        .set(auth(tok.admin))
        .send({ assignedParishId: unitId('A1P1Z1A1PA1') })
        .expect(200);
    });
  });

  describe('audit log', () => {
    it('writes one row per edit and per reassignment, with actor and before/after', async () => {
      await http()
        .patch(`/converts/${convertIn['A1P1Z1A1']}`)
        .set(auth(tok.areaA1))
        .send({ phone: '+2340000099999' })
        .expect(200);
      await http()
        .patch(`/converts/${convertIn['A1P1Z1A1PA1']}`)
        .set(auth(tok.areaA1))
        .send({ assignedParishId: unitId('A1P1Z1A1PA2') })
        .expect(200);

      const rows = await db.query<{
        action: string;
        actor_user_id: string;
        before_values: Record<string, unknown>;
        after_values: Record<string, unknown>;
      }>(
        `SELECT action, actor_user_id, before_values, after_values
           FROM convert_audit WHERE convert_id = $1 ORDER BY id`,
        [convertIn['A1P1Z1A1']],
      );
      const last = rows.rows[rows.rows.length - 1];
      expect(last.action).toBe('edit');
      expect(last.actor_user_id).toBe(userId('areaA1'));
      expect(last.after_values).toMatchObject({ phone: '+2340000099999' });
      expect(last.before_values).toHaveProperty('phone');

      const moved = await db.query<{ action: string; actor_user_id: string }>(
        `SELECT action, actor_user_id FROM convert_audit
          WHERE convert_id = $1 AND action = 'reassign' ORDER BY id DESC LIMIT 1`,
        [convertIn['A1P1Z1A1PA1']],
      );
      expect(moved.rows[0].actor_user_id).toBe(userId('areaA1'));
    });

    it('the audit log cannot be rewritten by the app role', async () => {
      // The app role holds SELECT and INSERT on the log only: no UPDATE, no DELETE.
      await expect(
        appRoleQuery(
          'areaA1',
          'UPDATE convert_audit SET action = $2 WHERE convert_id = $1',
          [convertIn['A1P1Z1A1'], 'edit'],
        ),
      ).rejects.toMatchObject({ code: '42501' });
    });
  });

  describe('roll-up totals', () => {
    it('reassigning a decision to another parish leaves the roll-up totals unchanged', async () => {
      await db.query('SELECT refresh_all_unit_stats()');
      const before = await db.query(
        'SELECT total_converts, total_members FROM unit_stats WHERE unit_id = $1',
        [unitId('A1P1Z1A1')],
      );
      await http()
        .patch(`/converts/${convertIn['A1P1Z1A1PA1']}`)
        .set(auth(tok.areaA1))
        .send({ assignedParishId: unitId('A1P1Z1A1PA1') })
        .expect(200);
      await db.query('SELECT refresh_all_unit_stats()');
      const after = await db.query(
        'SELECT total_converts, total_members FROM unit_stats WHERE unit_id = $1',
        [unitId('A1P1Z1A1')],
      );
      expect(after.rows[0]).toEqual(before.rows[0]);
    });
  });
});

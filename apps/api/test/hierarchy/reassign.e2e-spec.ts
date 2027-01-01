/**
 * REASSIGNMENT, VISIBILITY, MEMBERS AND AUDIT, against real Postgres (migration 025).
 *
 * A convert keeps its owner unit when it is reassigned. After an area leader moves
 * it to parish PA2 and follow-up worker W:
 *   1. visibility: PA2's pastor sees and edits it; W sees and works it (notes,
 *      stage, reminders); the owner unit and every ancestor still see it; a parish
 *      that is neither owner nor receiver cannot; it counts once in the roll-up.
 *   2. side effects: the old worker's open reminders are closed (done ones stay with
 *      their person); a fresh Day 1 call, Day 3 pray and Day 7 visit plan is made for
 *      the new worker; both the worker and the receiving pastor get an in-app
 *      notification. The clock is simulated with app.clock so due dates are exact.
 *   3. members: a leader edits a member anywhere in its subtree; outside it is 403.
 *   4. audit: Admin only; phone numbers show the last 3 digits; old rows are purged
 *      after 24 months, and only by Admin.
 */
import { INestApplication } from '@nestjs/common';
import { Client } from 'pg';
import request from 'supertest';
import { createApp } from '../../src/app.module.app';
import { buildFixture } from './fixture';
import {
  ADMIN_DATABASE_URL,
  auth,
  DATABASE_URL,
  Ctx,
  Fixture,
  login,
  makeCtx,
} from './helpers';

jest.setTimeout(180_000);

const DAY = 24 * 3600 * 1000;

describe('Reassignment, visibility, members and audit (real Postgres)', () => {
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

  const PA1 = 'A1P1Z1A1PA1';
  const PA2 = 'A1P1Z1A1PA2';
  const AREA = 'A1P1Z1A1';
  const PHONE = '+2348012345678';

  /** Runs statements as the non-superuser app role, as one user, with an optional simulated clock. */
  async function asAppRole<T = unknown>(
    userKey: string,
    statements: Array<{ sql: string; params?: unknown[] }>,
    clockIso?: string,
  ): Promise<T[][]> {
    const c = new Client({ connectionString: DATABASE_URL });
    await c.connect();
    try {
      await c.query('BEGIN');
      await c.query("SELECT set_config('app.user_id', $1, true)", [
        userId(userKey),
      ]);
      if (clockIso)
        await c.query("SELECT set_config('app.clock', $1, true)", [clockIso]);
      const out: T[][] = [];
      for (const s of statements) {
        const res = await c.query(s.sql, s.params ?? []);
        out.push(res.rows as T[]);
      }
      await c.query('COMMIT');
      return out;
    } catch (e) {
      await c.query('ROLLBACK').catch(() => undefined);
      throw e;
    } finally {
      await c.end();
    }
  }

  let decision: string; // owned by PA1, reassigned in section 1
  let pa3Id: string;
  let pa3UserId: string;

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

    // A third parish under the same area: a real sibling of PA1 and PA2 that
    // is neither owner nor receiver of the decision.
    const pa3 = await db.query<{ id: string }>(
      `INSERT INTO org_units (parent_id, level, name)
       VALUES ($1, 'parish', 'Parish THREE') RETURNING id`,
      [unitId(AREA)],
    );
    pa3Id = pa3.rows[0].id;
    const pu = await db.query<{ id: string }>(
      `INSERT INTO users (name, phone, role, org_unit_id)
       VALUES ('pa3 pastor', '+2340000000099', 'PARISH_PASTOR_ADMIN', $1)
       RETURNING id`,
      [pa3Id],
    );
    pa3UserId = pu.rows[0].id;

    const res = await http()
      .post('/converts')
      .set(auth(tok.admin))
      .send({
        fullName: 'Reassigned decision',
        ownerOrgUnitId: unitId(PA1),
        phone: PHONE,
        consentGiven: true,
        decisionDate: '2026-12-01',
      })
      .expect(201);
    decision = res.body.id as string;
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  describe('1. visibility after reassignment', () => {
    it('before reassignment the receiving parish cannot see the decision', async () => {
      await http()
        .get(`/converts/${decision}`)
        .set(auth(tok.parish2))
        .expect(404);
    });

    it('the area leader moves it to PA2 and follow-up worker soulWinner1', async () => {
      const res = await http()
        .patch(`/converts/${decision}`)
        .set(auth(tok.areaA1))
        .send({
          assignedParishId: unitId(PA2),
          assignedFollowupUserId: userId('soulWinner1'),
        })
        .expect(200);
      expect(res.body.owner_org_unit_id).toBe(unitId(PA1));
      expect(res.body.assigned_parish_id).toBe(unitId(PA2));
    });

    it('the receiving parish pastor sees it and may edit it', async () => {
      await http()
        .get(`/converts/${decision}`)
        .set(auth(tok.parish2))
        .expect(200);
      await http()
        .patch(`/converts/${decision}`)
        .set(auth(tok.parish2))
        .send({ notes: 'Pastor PA2 note' })
        .expect(200);
    });

    it('the follow-up worker sees it and may change its notes and stage', async () => {
      await http()
        .get(`/converts/${decision}`)
        .set(auth(tok.soulWinner1))
        .expect(200);
      await http()
        .patch(`/converts/${decision}`)
        .set(auth(tok.soulWinner1))
        .send({ notes: 'Worker note', stage: 'Baptismal Class' })
        .expect(200);
    });

    it('the follow-up worker sees its reminders and may complete them', async () => {
      const list = await http()
        .get('/followup/tasks')
        .set(auth(tok.soulWinner1))
        .expect(200);
      const task = (
        list.body as Array<{ id: string; convert_id: string; status: string }>
      ).find((t) => t.convert_id === decision && t.status === 'pending');
      expect(task).toBeDefined();
      await http()
        .post(`/followup/tasks/${task!.id}/complete`)
        .set(auth(tok.soulWinner1))
        .send({ outcome: 'Reached by phone' })
        .expect(200);
    });

    it('the owner unit keeps seeing and editing it', async () => {
      await http()
        .get(`/converts/${decision}`)
        .set(auth(tok.parish1))
        .expect(200);
      await http()
        .patch(`/converts/${decision}`)
        .set(auth(tok.parish1))
        .send({ notes: 'Owner note' })
        .expect(200);
    });

    it('every ancestor of the owner unit still sees it', async () => {
      for (const who of [
        'areaA1',
        'zoneA1',
        'provinceA1',
        'regionA1',
        'countryA',
      ] as const) {
        await http()
          .get(`/converts/${decision}`)
          .set(auth(tok[who]))
          .expect(200);
      }
    });

    it('a country that does not own it cannot see it', async () => {
      await http()
        .get(`/converts/${decision}`)
        .set(auth(tok.countryB))
        .expect(404);
    });

    it('a sibling parish that is neither owner nor receiver cannot see it (database)', async () => {
      // The PA3 pastor is a real user in a real sibling parish.
      const c = new Client({ connectionString: DATABASE_URL });
      await c.connect();
      try {
        await c.query('BEGIN');
        await c.query("SELECT set_config('app.user_id', $1, true)", [
          pa3UserId,
        ]);
        const seen = await c.query(
          'SELECT count(*)::int AS n FROM converts WHERE id = $1',
          [decision],
        );
        expect(seen.rows[0].n).toBe(0);
        await c.query('ROLLBACK');
      } finally {
        await c.end();
      }
    });

    it('counts the decision once in each ancestor roll-up, under its owner', async () => {
      await db.query('SELECT refresh_all_unit_stats()');
      const owned = await db.query<{ n: number }>(
        `SELECT count(*)::int AS n FROM converts c
           JOIN org_units o ON o.id = c.owner_org_unit_id
          WHERE o.path <@ (SELECT path FROM org_units WHERE id = $1)`,
        [unitId(AREA)],
      );
      const rolled = await db.query<{ total_converts: number }>(
        'SELECT total_converts FROM unit_stats WHERE unit_id = $1',
        [unitId(AREA)],
      );
      expect(Number(rolled.rows[0].total_converts)).toBe(owned.rows[0].n);
      // The receiving parish does not count it: the owner does.
      const pa2 = await db.query<{ n: number }>(
        `SELECT count(*)::int AS n FROM converts WHERE owner_org_unit_id = $1 AND id = $2`,
        [unitId(PA2), decision],
      );
      expect(pa2.rows[0].n).toBe(0);
    });
  });

  describe('2. reassignment side effects (simulated clock)', () => {
    let decisionB: string;
    const CLOCK_1 = '2027-01-10T09:00:00Z';
    const CLOCK_2 = '2027-01-20T09:00:00Z';

    beforeAll(async () => {
      const res = await http()
        .post('/converts')
        .set(auth(tok.admin))
        .send({
          fullName: 'Side effects decision',
          ownerOrgUnitId: unitId(PA1),
          consentGiven: true,
          decisionDate: '2026-12-01',
        })
        .expect(201);
      decisionB = res.body.id as string;
      // Worker followup1 takes it on at CLOCK_1: plan dated from that moment.
      await asAppRole(
        'areaA1',
        [
          {
            sql: 'UPDATE converts SET assigned_followup_user_id = $2 WHERE id = $1',
            params: [decisionB, userId('followup1')],
          },
        ],
        CLOCK_1,
      );
      // followup1 completes the Day 1 call before the handover: a done reminder.
      await db.query(
        `UPDATE followup_tasks SET status = 'done', completed_at = $2, outcome = 'called'
          WHERE convert_id = $1 AND assigned_user_id = $3 AND kind = 'call'`,
        [decisionB, CLOCK_1, userId('followup1')],
      );
    });

    it('the previous worker’s open reminders are closed; the done one keeps its person', async () => {
      await asAppRole(
        'areaA1',
        [
          {
            sql: 'UPDATE converts SET assigned_followup_user_id = $2 WHERE id = $1',
            params: [decisionB, userId('soulWinner1')],
          },
        ],
        CLOCK_2,
      );
      const rows = await db.query<{
        assigned_user_id: string;
        kind: string;
        status: string;
      }>(
        `SELECT assigned_user_id, kind, status FROM followup_tasks
          WHERE convert_id = $1 ORDER BY created_at, kind`,
        [decisionB],
      );
      const oldOpen = rows.rows.filter(
        (r) =>
          r.assigned_user_id === userId('followup1') && r.status !== 'done',
      );
      expect(oldOpen.length).toBeGreaterThan(0);
      for (const r of oldOpen) expect(r.status).toBe('cancelled');
      const oldDone = rows.rows.filter(
        (r) =>
          r.assigned_user_id === userId('followup1') && r.status === 'done',
      );
      expect(oldDone.length).toBe(1);
    });

    it('creates a fresh Day 1 call, Day 3 pray and Day 7 visit for the new worker, dated from the reassignment', async () => {
      const at = Date.parse(CLOCK_2);
      const rows = await db.query<{
        kind: string;
        due_at: Date;
        status: string;
      }>(
        `SELECT kind, due_at, status FROM followup_tasks
          WHERE convert_id = $1 AND assigned_user_id = $2 AND kind IN ('call','pray','visit')
            AND status = 'pending'
          ORDER BY kind`,
        [decisionB, userId('soulWinner1')],
      );
      const byKind = Object.fromEntries(
        rows.rows.map((r) => [r.kind, new Date(r.due_at).getTime()]),
      );
      expect(byKind.call).toBe(at + 1 * DAY);
      expect(byKind.pray).toBe(at + 3 * DAY);
      expect(byKind.visit).toBe(at + 7 * DAY);
    });

    it('notifies the new worker (in-app) and the receiving parish pastor', async () => {
      const worker = await http()
        .get('/notifications')
        .set(auth(tok.soulWinner1))
        .expect(200);
      const w = (
        worker.body as Array<{ kind: string; convert_id: string }>
      ).find(
        (n) => n.kind === 'followup_assigned' && n.convert_id === decisionB,
      );
      expect(w).toBeDefined();
    });

    it('notifies the receiving parish pastor when a decision is moved to their parish', async () => {
      const pastor = await http()
        .get('/notifications')
        .set(auth(tok.parish2))
        .expect(200);
      const p = (
        pastor.body as Array<{ kind: string; convert_id: string; id: string }>
      ).find((n) => n.kind === 'parish_received' && n.convert_id === decision);
      expect(p).toBeDefined();

      await http()
        .post(`/notifications/${p!.id}/read`)
        .set(auth(tok.parish2))
        .expect(200);
      // Another user cannot mark it read: it is not theirs.
      await http()
        .post(`/notifications/${p!.id}/read`)
        .set(auth(tok.parish1))
        .expect(404);
    });

    it('a reassignment with no change writes no side effects', async () => {
      const before = await db.query<{ n: number }>(
        'SELECT count(*)::int AS n FROM followup_tasks WHERE convert_id = $1',
        [decisionB],
      );
      await asAppRole(
        'areaA1',
        [
          {
            sql: 'UPDATE converts SET notes = notes WHERE id = $1',
            params: [decisionB],
          },
        ],
        CLOCK_2,
      );
      const after = await db.query<{ n: number }>(
        'SELECT count(*)::int AS n FROM followup_tasks WHERE convert_id = $1',
        [decisionB],
      );
      expect(after.rows[0].n).toBe(before.rows[0].n);
    });
  });

  describe('3. members: leaders edit within their subtree', () => {
    let memberId: string;

    beforeAll(async () => {
      const m = await db.query<{ id: string }>(
        'SELECT id FROM members WHERE org_unit_id = $1 ORDER BY created_at LIMIT 1',
        [unitId(PA1)],
      );
      memberId = m.rows[0].id;
    });

    it('an area leader edits a member in a parish below it', async () => {
      const res = await http()
        .patch(`/members/${memberId}`)
        .set(auth(tok.areaA1))
        .send({ phone: '+2348099887766' })
        .expect(200);
      expect(res.body.phone).toBe('+2348099887766');
    });

    it('the owning parish pastor edits it too', async () => {
      await http()
        .patch(`/members/${memberId}`)
        .set(auth(tok.parish1))
        .send({ address: 'Edited by pastor' })
        .expect(200);
    });

    it('a country outside that subtree is refused with 403', async () => {
      const res = await http()
        .patch(`/members/${memberId}`)
        .set(auth(tok.countryB))
        .send({ address: 'Not allowed' })
        .expect(403);
      expect(res.body.message).toMatch(/outside your scope/i);
    });

    it('a sibling parish pastor is refused with 403', async () => {
      await http()
        .patch(`/members/${memberId}`)
        .set(auth(tok.parish2))
        .send({ address: 'Not allowed' })
        .expect(403);
    });

    it('every member edit writes an audit row with the actor', async () => {
      const rows = await db.query<{ actor_user_id: string }>(
        'SELECT actor_user_id FROM member_audit WHERE member_id = $1 ORDER BY id',
        [memberId],
      );
      expect(rows.rows.map((r) => r.actor_user_id)).toEqual([
        userId('areaA1'),
        userId('parish1'),
      ]);
    });
  });

  describe('4. audit: Admin only, phones masked, 24-month retention', () => {
    it('Admin reads the convert audit trail, with the phone masked to the last 3 digits', async () => {
      // A phone edit is what the audit records; creation is not an edit.
      await http()
        .patch(`/converts/${decision}`)
        .set(auth(tok.areaA1))
        .send({ phone: '+2348011112222' })
        .expect(200);
      const res = await http()
        .get(`/converts/${decision}/audit`)
        .set(auth(tok.admin))
        .expect(200);
      const rows = res.body as Array<{
        action: string;
        after_values: Record<string, unknown>;
        before_values: Record<string, unknown>;
      }>;
      expect(rows.map((r) => r.action)).toContain('reassign');
      const phoneRows = rows.filter((r) => 'phone' in r.before_values);
      expect(phoneRows.length).toBeGreaterThan(0);
      for (const r of rows) {
        const shown = String(r.before_values.phone ?? '');
        expect(shown).not.toContain('2348012345678');
        expect(shown).not.toContain('2348011112222');
      }
      const edit = phoneRows.find((r) => r.action === 'edit')!;
      expect(String(edit.before_values.phone)).toMatch(/^•+678$/);
      expect(String(edit.after_values.phone)).toMatch(/^•+222$/);
      // The raw number never appears anywhere in the response.
      expect(JSON.stringify(res.body)).not.toContain('2348012345678');
    });

    it('a leader, a pastor and a worker are refused the audit trail with 403', async () => {
      for (const who of ['areaA1', 'parish2', 'soulWinner1'] as const) {
        await http()
          .get(`/converts/${decision}/audit`)
          .set(auth(tok[who]))
          .expect(403);
      }
    });

    it('the database also hides the audit rows from a leader', async () => {
      const rows = await asAppRole<{ n: number }>('areaA1', [
        {
          sql: 'SELECT count(*)::int AS n FROM convert_audit WHERE convert_id = $1',
          params: [decision],
        },
      ]);
      expect(rows[0][0].n).toBe(0);
    });

    it('Admin reads the member audit trail, masked, and a leader is refused', async () => {
      const m = await db.query<{ id: string }>(
        'SELECT member_id AS id FROM member_audit ORDER BY id LIMIT 1',
      );
      const res = await http()
        .get(`/members/${m.rows[0].id}/audit`)
        .set(auth(tok.admin))
        .expect(200);
      expect(JSON.stringify(res.body)).not.toContain('2348099887766');
      await http()
        .get(`/members/${m.rows[0].id}/audit`)
        .set(auth(tok.areaA1))
        .expect(403);
    });

    it('retention: 24 months, registered in retention_policy', async () => {
      const rp = await db.query<{ table_name: string; retain_days: number }>(
        `SELECT table_name, retain_days FROM retention_policy
          WHERE table_name IN ('convert_audit','member_audit') ORDER BY table_name`,
      );
      expect(rp.rows).toEqual([
        { table_name: 'convert_audit', retain_days: 730 },
        { table_name: 'member_audit', retain_days: 730 },
      ]);
    });

    it('purge removes rows older than 24 months and keeps recent ones; only Admin may purge', async () => {
      // Insert one old and one recent row as the schema owner (a test fixture).
      await db.query(
        `INSERT INTO convert_audit (convert_id, actor_user_id, action, before_values, after_values, created_at)
         VALUES ($1, $2, 'edit', '{}', '{}', now() - interval '800 days'),
                ($1, $2, 'edit', '{}', '{}', now() - interval '10 days')`,
        [decision, userId('areaA1')],
      );
      // A leader cannot see or delete them.
      const leader = await asAppRole<{ n: number }>('areaA1', [
        {
          sql: 'SELECT purge_audit_older_than(730) AS n',
        },
      ]).catch((e) => e);
      expect((leader as { code?: string }).code).toBe('42501');

      const purged = await asAppRole<{ n: number }>('admin', [
        { sql: 'SELECT purge_audit_older_than(730) AS n' },
      ]);
      expect(Number(purged[0][0].n)).toBeGreaterThanOrEqual(1);

      const left = await db.query<{ days: number }>(
        `SELECT extract(day FROM now() - created_at)::int AS days
           FROM convert_audit WHERE convert_id = $1`,
        [decision],
      );
      expect(left.rows.every((r) => r.days < 730)).toBe(true);
      expect(left.rows.some((r) => r.days === 10)).toBe(true);
    });
  });
});

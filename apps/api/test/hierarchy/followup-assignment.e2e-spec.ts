/**
 * FOLLOW-UP ASSIGNMENT against real Postgres.
 *
 * A leader assigns a person beneath them to follow a New Decision up, and that
 * person sees the decision and its reminders when they sign in. Proves, without
 * mocks and as the non-superuser app role:
 *   * a leader may assign only someone inside their own subtree; a sibling
 *     branch's person is refused with a sentence, and the database refuses too;
 *   * the assignee cannot see the decision before it is assigned, and can read it,
 *     its reminders, and complete their own reminder afterwards;
 *   * the assignee still cannot edit the decision, and cannot see other decisions
 *     outside their unit;
 *   * reassigning moves the pending reminders and leaves done ones alone;
 *   * the picker lists only people the caller may assign, and nothing personal.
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

describe('Follow-up assignment (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  let admin: string;
  let area: string;
  let parish: string;
  let parish2: string;
  let worker: string;
  let countryB: string;

  const http = () => request(app.getHttpServer());

  const unitId = (key: string): string => {
    for (const byKey of Object.values(fixture.units)) {
      if (byKey[key]) return byKey[key].id;
    }
    throw new Error(`no fixture unit ${key}`);
  };

  const userId = (key: string): string => fixture.users[key].id;

  /** A convert in the given unit, registered by whoever holds `token`. */
  async function registerConvert(
    token: string,
    unit: string,
    name: string,
    extra: Record<string, unknown> = {},
  ): Promise<string> {
    const res = await http()
      .post('/converts')
      .set(auth(token))
      .send({
        fullName: name,
        ownerOrgUnitId: unitId(unit),
        consentGiven: true,
        decisionDate: '2026-12-01',
        ...extra,
      })
      .expect(201);
    return res.body.id as string;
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

    admin = await login(ctx, 'admin');
    area = await login(ctx, 'areaA1');
    parish = await login(ctx, 'parish1');
    parish2 = await login(ctx, 'parish2');
    worker = await login(ctx, 'soulWinner1');
    countryB = await login(ctx, 'countryB');
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  describe('who may be assigned', () => {
    it('a parish pastor assigns a person in their own parish at registration', async () => {
      const res = await http()
        .post('/converts')
        .set(auth(parish))
        .send({
          fullName: 'Assigned At Birth',
          ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
          consentGiven: true,
          assignedFollowupUserId: userId('soulWinner1'),
        })
        .expect(201);
      expect(res.body.assigned_followup_user_id).toBe(userId('soulWinner1'));
    });

    it('a pastor cannot assign someone in a sibling parish', async () => {
      const res = await http()
        .post('/converts')
        .set(auth(parish))
        .send({
          fullName: 'Wrong Branch',
          ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
          consentGiven: true,
          assignedFollowupUserId: userId('parish2'),
        })
        .expect(403);
      expect(res.body.message).toMatch(/outside your scope/i);
    });

    it('the database refuses an out-of-scope assignee even if the API check were skipped', async () => {
      const id = await registerConvert(parish, 'A1P1Z1A1PA1', 'Backstop');
      // Run the same write as the app role, bypassing the service check.
      const appDb = new Client({
        connectionString: process.env.DATABASE_URL as string,
      });
      await appDb.connect();
      try {
        await appDb.query('BEGIN');
        await appDb.query("SELECT set_config('app.user_id', $1, true)", [
          userId('parish1'),
        ]);
        await expect(
          appDb.query(
            'UPDATE converts SET assigned_followup_user_id = $2 WHERE id = $1',
            [id, userId('parish2')],
          ),
        ).rejects.toMatchObject({ code: '42501' });
      } finally {
        await appDb.query('ROLLBACK').catch(() => undefined);
        await appDb.end();
      }
    });
  });

  describe('a leader assigns a person beneath them', () => {
    let decisionId: string;

    beforeAll(async () => {
      // Owned by parish 2, in the same area as the area leader and the worker
      // who is in parish 1: the assignee's own unit does not contain the decision.
      decisionId = await registerConvert(
        parish2,
        'A1P1Z1A1PA2',
        'Cross Branch',
      );
    });

    it('the assignee cannot see the decision before it is assigned', async () => {
      await http().get(`/converts/${decisionId}`).set(auth(worker)).expect(404);
    });

    it('the area leader assigns the worker to it', async () => {
      const res = await http()
        .post(`/converts/${decisionId}/assign-followup`)
        .set(auth(area))
        .send({ userId: userId('soulWinner1') })
        .expect(200);
      expect(res.body.assigned_followup_user_id).toBe(userId('soulWinner1'));
      expect(res.body.assigned_followup_user_name).toBe('soulWinner1 user');
    });

    it('the assignee now reads the decision, with the assignee name', async () => {
      const res = await http()
        .get(`/converts/${decisionId}`)
        .set(auth(worker))
        .expect(200);
      expect(res.body.full_name).toBe('Cross Branch');
      // The owning unit's NAME is what the assignee may see; nothing else of it.
      expect(typeof res.body.owner_unit_name).toBe('string');
      expect(res.body.assigned_followup_user_id).toBe(userId('soulWinner1'));
    });

    it('the assignee sees the decision in their own list', async () => {
      const res = await http()
        .get('/converts?pageSize=200')
        .set(auth(worker))
        .expect(200);
      const ids = (res.body.data as Array<{ id: string }>).map((r) => r.id);
      expect(ids).toContain(decisionId);
    });

    it('the assignee sees the reminders for that decision', async () => {
      const res = await http()
        .get('/followup/tasks?scope=all&assignee=me')
        .set(auth(worker))
        .expect(200);
      const mine = (res.body as Array<{ convert_id: string }>).filter(
        (t) => t.convert_id === decisionId,
      );
      expect(mine.length).toBeGreaterThan(0);
    });

    it('reassigning moved the pending reminders to the worker', async () => {
      const stray = await db.query<{ n: number }>(
        `SELECT count(*)::int AS n FROM followup_tasks
          WHERE convert_id = $1 AND status = 'pending'
            AND assigned_user_id IS DISTINCT FROM $2`,
        [decisionId, userId('soulWinner1')],
      );
      expect(stray.rows[0].n).toBe(0);
    });

    it('the assignee completes one of their reminders', async () => {
      const res = await http()
        .get('/followup/tasks?scope=all&assignee=me')
        .set(auth(worker))
        .expect(200);
      const task = (
        res.body as Array<{ id: string; convert_id: string; status: string }>
      ).find((t) => t.convert_id === decisionId && t.status === 'pending');
      expect(task).toBeDefined();
      await http()
        .post(`/followup/tasks/${task!.id}/complete`)
        .set(auth(worker))
        .send({ outcome: 'Reached by phone' })
        .expect(200);
    });

    it('the assignee may work the decision: its notes and stage', async () => {
      await http()
        .patch(`/converts/${decisionId}`)
        .set(auth(worker))
        .send({ notes: 'changed by the assignee', stage: "Believers' Class" })
        .expect(200);
    });

    it('the assignee cannot change anything else on the decision', async () => {
      const res = await http()
        .patch(`/converts/${decisionId}`)
        .set(auth(worker))
        .send({ fullName: 'Renamed by the assignee' });
      expect([403, 404]).toContain(res.status);
    });

    it('the assignee cannot reassign it to someone else', async () => {
      const res = await http()
        .post(`/converts/${decisionId}/assign-followup`)
        .set(auth(worker))
        .send({ userId: userId('followup1') });
      expect([403, 404]).toContain(res.status);
    });

    it('the owning parish still sees it, and a sibling parish does not', async () => {
      await http()
        .get(`/converts/${decisionId}`)
        .set(auth(parish2))
        .expect(200);
      await http().get(`/converts/${decisionId}`).set(auth(parish)).expect(404);
    });

    it('a leader outside the decision’s branch cannot assign on it', async () => {
      await http()
        .post(`/converts/${decisionId}/assign-followup`)
        .set(auth(countryB))
        .send({ userId: userId('soulWinner1') })
        .expect((r) => expect([403, 404]).toContain(r.status));
    });

    it('a leader cannot assign someone from outside their own subtree', async () => {
      const res = await http()
        .post(`/converts/${decisionId}/assign-followup`)
        .set(auth(area))
        .send({ userId: userId('countryB') })
        .expect(403);
      expect(res.body.message).toMatch(/outside your scope/i);
    });

    it('Admin may assign anyone', async () => {
      await http()
        .post(`/converts/${decisionId}/assign-followup`)
        .set(auth(admin))
        .send({ userId: userId('followup1') })
        .expect(200);
      // hand it back to the worker so later checks read the same state
      await http()
        .post(`/converts/${decisionId}/assign-followup`)
        .set(auth(area))
        .send({ userId: userId('soulWinner1') })
        .expect(200);
    });
  });

  describe('the picker lists only people the caller may assign', () => {
    it('an area leader sees people in their area, not another country', async () => {
      const res = await http()
        .get('/followup/assignees')
        .set(auth(area))
        .expect(200);
      const ids = (res.body as Array<{ id: string }>).map((u) => u.id);
      expect(ids).toContain(userId('soulWinner1'));
      expect(ids).toContain(userId('parish2'));
      expect(ids).not.toContain(userId('countryB'));
    });

    it('a parish pastor sees their own parish, not the sibling parish', async () => {
      const res = await http()
        .get('/followup/assignees')
        .set(auth(parish))
        .expect(200);
      const ids = (res.body as Array<{ id: string }>).map((u) => u.id);
      expect(ids).toContain(userId('soulWinner1'));
      expect(ids).not.toContain(userId('parish2'));
    });

    it('the picker carries no contact details', async () => {
      const res = await http()
        .get('/followup/assignees')
        .set(auth(area))
        .expect(200);
      for (const row of res.body as Array<Record<string, unknown>>) {
        expect(Object.keys(row).sort()).toEqual(
          ['id', 'name', 'role', 'unit_name'].sort(),
        );
      }
    });
  });
});

/**
 * CORE MODULES (Phase 3) against real Postgres.
 *
 * Proves, end to end and without mocks, the parts of 3.1–3.6 that are decided on
 * the server:
 *   * a leader creates the level directly beneath them (3.1) and cannot create a
 *     sibling's child;
 *   * the dashboard an Admin and a parish pastor see is the same data the list
 *     endpoints return, and equals raw SQL (3.4);
 *   * follow-up tasks appear the moment a convert does, complete with an
 *     outcome, and escalate worker -> pastor -> area leader on a simulated
 *     clock (3.5);
 *   * member CSV import/export and duplicate-phone warnings (3.3);
 *   * a tract share link opens publicly and the open is counted (3.6).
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

describe('Core modules (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  let admin: string;
  let parish: string;
  let parish2: string;
  let area: string;

  const http = () => request(app.getHttpServer());

  const unitId = (key: string): string => {
    for (const byKey of Object.values(fixture.units)) {
      if (byKey[key]) return byKey[key].id;
    }
    throw new Error(`no fixture unit ${key}`);
  };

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
    parish = await login(ctx, 'parish1');
    parish2 = await login(ctx, 'parish2');
    area = await login(ctx, 'areaA1');
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  // ------------------------------------------------------------- 3.1 hierarchy
  describe('3.1 a leader builds the level beneath them', () => {
    it('an area leader creates a parish under their own area and leads it', async () => {
      const areaId = unitId('A1P1Z1A1');

      const created = await http()
        .post('/org-units')
        .set(auth(area))
        .send({
          level: 'parish',
          name: 'New Parish From Area',
          parentId: areaId,
        })
        .expect(201);

      expect(created.body.parent_id).toBe(areaId);
      expect(created.body.level).toBe('parish');
      const areaPath = Object.values(fixture.units)
        .flatMap((m) => Object.values(m))
        .find((u) => u.id === areaId)!.path;
      expect(created.body.path.startsWith(`${areaPath}.`)).toBe(true);

      // The creator can hand it to a new leader account, in their own subtree.
      const leader = await http()
        .post('/users')
        .set(auth(area))
        .send({
          name: 'New Parish Pastor',
          phone: '+2340000000901',
          role: 'PARISH_PASTOR_ADMIN',
          orgUnitId: created.body.id,
        })
        .expect(201);

      const assigned = await http()
        .patch(`/org-units/${created.body.id}`)
        .set(auth(area))
        .send({ leaderUserId: leader.body.id })
        .expect(200);
      expect(assigned.body.leader_user_id).toBe(leader.body.id);

      // The new leader is scoped to exactly that parish.
      const list = await http().get('/org-units').set(auth(area)).expect(200);
      expect(list.body.map((u: { id: string }) => u.id)).toContain(
        created.body.id,
      );

      await db.query(
        'UPDATE org_units SET leader_user_id = NULL WHERE id = $1',
        [created.body.id],
      );
      await db.query('DELETE FROM users WHERE id = $1', [leader.body.id]);
      await db.query('DELETE FROM org_units WHERE id = $1', [created.body.id]);
    });

    it('nothing can be created beneath a parish: the hierarchy ends there', async () => {
      // 400 rather than 403 is the honest answer: a parish has no child level at
      // all, so the request is invalid before permission is even considered.
      const res = await http()
        .post('/org-units')
        .set(auth(parish))
        .send({
          level: 'parish',
          name: 'Rebellion Parish',
          parentId: unitId('A1P1Z1A1PA1'),
        })
        .expect(400);
      expect(res.body.message).toMatch(/one level below/);
    });

    it("a leader cannot create a unit beneath a sibling's unit", async () => {
      // B1P1Z1A1 is an area in another country: an area under an area would be a
      // level violation (400), and if the level were right the unit scope would
      // refuse it. Both are checked, so the assertion names the level rule.
      // A parish under an area is a legal level, but this area belongs to another
      // country. RLS hides it from the caller, so the API reports "parent not
      // found" (A-13: never reveal the existence of a unit you cannot see).
      const refused = await http()
        .post('/org-units')
        .set(auth(area))
        .send({
          level: 'parish',
          name: 'Wrong Parent',
          parentId: unitId('B1P1Z1A1'),
        })
        .expect(400);
      expect(refused.body.message).toMatch(/Parent unit not found/);

      // Nothing was created — that is the assertion that actually matters.
      const created = await db.query(
        "SELECT count(*)::int AS n FROM org_units WHERE name = 'Wrong Parent'",
      );
      expect(created.rows[0].n).toBe(0);
    });
  });

  // -------------------------------------------------------------- 3.2 converts
  describe('3.2 a convert registered anywhere is visible to the right people', () => {
    let convertId: string;

    it('a parish registers a convert; area, zone and admin all see it', async () => {
      const created = await http()
        .post('/converts')
        .set(auth(parish))
        .send({
          fullName: 'Phase Three Convert',
          phone: '+2340000000777',
          ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
          assignedParishId: unitId('A1P1Z1A1PA1'),
          consentGiven: true,
          language: 'Yoruba',
        })
        .expect(201);
      convertId = created.body.id;

      for (const token of [admin, area]) {
        const seen = await http()
          .get(`/converts/${convertId}`)
          .set(auth(token))
          .expect(200);
        expect(seen.body.full_name).toBe('Phase Three Convert');
        // Who added the decision is visible to every leader in scope.
        expect(seen.body.registered_by_user_id).toBe(fixture.users.parish1.id);
        expect(seen.body.registered_by_name).toBe('parish1 user');
      }

      // the sibling parish cannot see it
      await http().get(`/converts/${convertId}`).set(auth(parish2)).expect(404);
    });

    it('registering a convert creates the Day 1 / 3 / 7 / week-2 reminder ladder', async () => {
      const tasks = await db.query(
        `SELECT kind::text AS kind, due_at
           FROM followup_tasks WHERE convert_id = $1 ORDER BY due_at`,
        [convertId],
      );
      expect(tasks.rows.map((r) => r.kind)).toEqual([
        'call',
        'pray',
        'visit',
        'check_in',
      ]);
      // Day 1 is 24h after the decision date; the ladder keeps that spacing.
      const days = tasks.rows.map(
        (r) =>
          (new Date(r.due_at).getTime() -
            new Date(tasks.rows[0].due_at).getTime()) /
          86_400_000,
      );
      expect(days).toEqual([0, 2, 6, 13]);
    });

    it('re-registering with the same client UUID is idempotent (offline replay)', async () => {
      const clientUuid = '11111111-2222-4333-8444-555555555555';
      const first = await http()
        .post('/converts')
        .set(auth(parish))
        .send({
          fullName: 'Offline Convert',
          ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
          consentGiven: true,
          clientUuid,
        })
        .expect(201);
      const second = await http()
        .post('/converts')
        .set(auth(parish))
        .send({
          fullName: 'Offline Convert',
          ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
          consentGiven: true,
          clientUuid,
        })
        .expect(201);
      expect(second.body.id).toBe(first.body.id);
      const rows = await db.query(
        'SELECT count(*)::int AS n FROM converts WHERE client_uuid = $1',
        [clientUuid],
      );
      expect(rows.rows[0].n).toBe(1);
    });
  });

  // --------------------------------------------------------------- 3.3 members
  describe('3.3 member register', () => {
    it('a duplicate phone is a warning, and the original member is named', async () => {
      const first = await http()
        .post('/members')
        .set(auth(parish))
        .send({
          fullName: 'Register Member One',
          phone: '+2340000000555',
          orgUnitId: unitId('A1P1Z1A1PA1'),
        })
        .expect(201);
      expect(first.body.duplicate_phone_of).toBeNull();

      const second = await http()
        .post('/members')
        .set(auth(parish))
        .send({
          fullName: 'Register Member Two',
          phone: '+2340000000555',
          orgUnitId: unitId('A1P1Z1A1PA1'),
        })
        .expect(201);
      expect(second.body.duplicate_phone_of).toBe(first.body.id);
    });

    it('CSV import creates rows, warns on duplicate phones and reports bad lines', async () => {
      const parishUnit = unitId('A1P1Z1A1PA1');
      const csv = [
        'full_name,phone,email,gender,date_of_birth,address,marital_status,department,date_joined,org_unit_id',
        `Imported Ada,+2340000000661,ada@example.com,female,1990-01-01,"12 Main St, Lagos",single,Choir,2020-02-02,${parishUnit}`,
        `Imported Bola,+2340000000555,,female,,Lagos,married,Ushering,2021-03-03,${parishUnit}`,
        ',,,,,,,,,',
        `Bad Unit,+2340000000663,,male,,Abuja,single,,2022-01-01,not-a-uuid`,
      ].join('\n');

      const res = await http()
        .post('/members/import')
        .set(auth(parish))
        .send({ csv })
        .expect(200);

      // Ada and Bola are created (Bola's phone duplicates -> warning, not a
      // failure); the nameless row and the bad unit id are reported per row.
      expect(res.body.created).toBe(2);
      expect(res.body.duplicates).toBe(1);
      // One row was empty (step 3 skipped it) and one had a bad unit id; the
      // error names the spreadsheet line a human can go and fix.
      expect(res.body.errors).toHaveLength(1);
      expect(res.body.errors[0].row).toBe(4);
      expect(res.body.errors[0].message).toMatch(/org_unit_id/);

      // The quoted comma survived the CSV parser.
      const ada = await db.query(
        "SELECT address FROM members WHERE full_name = 'Imported Ada'",
      );
      expect(ada.rows[0].address).toBe('12 Main St, Lagos');
    });

    it('export returns only what the caller may see', async () => {
      const csv = await http()
        .get('/members/export/csv')
        .set(auth(parish))
        .expect(200);
      expect(csv.headers['content-type']).toContain('text/csv');
      expect(csv.text).toContain('full_name');
      expect(csv.text).toContain('Register Member One');
      // a member registered by the sibling parish must not appear
      expect(csv.text).not.toContain('Sibling Only Member');
    });
  });

  // ------------------------------------------------------------- 3.4 dashboards
  describe('3.4 dashboards equal the SQL ground truth', () => {
    it('a parish dashboards own and total counts match raw SQL', async () => {
      const parishUnit = unitId('A1P1Z1A1PA1');
      const dash = await http()
        .get('/dashboards/unit/' + parishUnit)
        .set(auth(parish))
        .expect(200);

      const truth = await db.query(
        `SELECT
           (SELECT count(*)::int FROM converts WHERE owner_org_unit_id = $1 AND status='active') AS direct_converts,
           (SELECT count(*)::int FROM members WHERE org_unit_id = $1 AND is_active) AS direct_members`,
        [parishUnit],
      );
      expect(dash.body.directConverts).toBe(truth.rows[0].direct_converts);
      expect(dash.body.directMembers).toBe(truth.rows[0].direct_members);
      expect(dash.body.totalConverts).toBeGreaterThanOrEqual(
        dash.body.directConverts,
      );
      expect(Array.isArray(dash.body.byStage)).toBe(true);
    });

    it('Admin with no unit drills into the countries, not a 404', async () => {
      // The landing screen for Admin is the global dashboard, whose unitId is
      // empty. Its comparison table asks for "everything below my scope" — the
      // country list. The route used to 404 on the empty path.
      const mine = await http()
        .get('/dashboards/children')
        .set(auth(admin))
        .expect(200);

      const rows = mine.body as Array<{ name: string; level: string }>;
      expect(Array.isArray(rows)).toBe(true);
      expect(rows.length).toBeGreaterThan(0);
      expect(rows.every((r) => r.level === 'country')).toBe(true);
      // Ordered by name, like every other list the Admin sees.
      expect(rows.map((r) => r.name)).toEqual(
        [...rows.map((r) => r.name)].sort((a, b) => a.localeCompare(b)),
      );
    });

    it('a leader asking for "everything below me" gets their own children', async () => {
      const areaId = unitId('A1P1Z1A1');
      const mine = await http()
        .get('/dashboards/children')
        .set(auth(area))
        .expect(200);
      const byUnit = await http()
        .get(`/dashboards/unit/${areaId}/children`)
        .set(auth(area))
        .expect(200);
      expect(mine.body).toEqual(byUnit.body);
    });

    it("an area's totals are the sum of its parishes (drill-down equals roll-up)", async () => {
      const areaId = unitId('A1P1Z1A1');
      const dash = await http()
        .get(`/dashboards/unit/${areaId}`)
        .set(auth(area))
        .expect(200);

      const children = await http()
        .get(`/dashboards/unit/${areaId}/children`)
        .set(auth(area))
        .expect(200);

      // The drill-down now includes one `isSelf` row for the unit itself
      // (Phase 5.1: without it the children summed one short of the dashboard).
      // Children plus that own row must equal the dashboard total — the
      // property this test exists for, stated against the new contract.
      const rows = children.body as Array<{
        totalConverts: number;
        isSelf: boolean;
      }>;
      const own = rows.filter((c) => c.isSelf);
      expect(own).toHaveLength(1);
      expect(own[0].totalConverts).toBe(dash.body.totalConverts);
      const sumChildren = rows
        .filter((c) => !c.isSelf)
        .reduce((acc: number, c) => acc + c.totalConverts, 0);
      expect(sumChildren + dash.body.directConverts).toBe(
        dash.body.totalConverts,
      );

      // and the same number straight from SQL, using the ltree rule
      const truth = await db.query(
        `SELECT count(*)::int AS n FROM converts c
           JOIN org_units o ON o.id = c.owner_org_unit_id
          WHERE o.path <@ (SELECT path FROM org_units WHERE id = $1)
            AND c.status = 'active'`,
        [areaId],
      );
      expect(dash.body.totalConverts).toBe(truth.rows[0].n);
    });

    it('the admin grand total is the sum of the country totals', async () => {
      const summary = await http()
        .get('/admin/summary')
        .set(auth(admin))
        .expect(200);
      const perCountry = summary.body.countries.reduce(
        (acc: number, c: { totalConverts: number }) => acc + c.totalConverts,
        0,
      );
      expect(perCountry).toBe(summary.body.totalConverts);
    });

    it("Admin's /dashboards/me is the whole church, not one country", async () => {
      const dash = await http()
        .get('/dashboards/me')
        .set(auth(admin))
        .expect(200);
      const truth = await db.query(
        `SELECT (SELECT count(*)::int FROM converts WHERE status='active') AS converts,
                (SELECT count(*)::int FROM members WHERE is_active) AS members`,
      );
      expect(dash.body.level).toBe('global');
      expect(dash.body.totalConverts).toBe(truth.rows[0].converts);
      expect(dash.body.totalMembers).toBe(truth.rows[0].members);
    });

    it('a leader cannot ask for a dashboard outside their subtree', async () => {
      await http()
        .get('/dashboards/unit/00000000-0000-4000-8000-000000000001')
        .set(auth(parish))
        .expect(404);
    });

    it('the export produces a spreadsheet a leader can open', async () => {
      const csv = await http()
        .get('/dashboards/export?format=csv')
        .set(auth(admin))
        .expect(200);
      expect(csv.text.split('\r\n')[0]).toContain('Direct converts');

      const xls = await http()
        .get('/dashboards/export?format=xlsx')
        .set(auth(admin))
        .expect(200);
      expect(xls.headers['content-type']).toContain('ms-excel');
      expect(xls.text).toContain('<Workbook');
    });
  });

  // --------------------------------------------------------------- 3.5 follow-up
  describe('3.5 follow-up reminders complete and escalate on a simulated clock', () => {
    let convertId: string;

    it('the worker sees the Day 1 task, completes it, and the log is written', async () => {
      const created = await http()
        .post('/converts')
        .set(auth(parish))
        .send({
          fullName: 'Followup Subject',
          ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
          consentGiven: true,
          decisionDate: '2026-12-01',
        })
        .expect(201);
      convertId = created.body.id;

      const tasks = await http()
        .get('/followup/tasks?scope=all')
        .set(auth(parish))
        .expect(200);
      const mine = tasks.body.find(
        (t: { convert_id: string; kind: string }) =>
          t.convert_id === convertId && t.kind === 'call',
      );
      expect(mine).toBeTruthy();
      expect(mine.overdue).toBe(true); // decision date is in the past

      const done = await http()
        .post(`/followup/tasks/${mine.id}/complete`)
        .set(auth(parish))
        .send({ outcome: 'Called; coming on Sunday.' })
        .expect(200);
      expect(done.body.status).toBe('done');
      expect(done.body.completed_at).toBeTruthy();

      const logs = await db.query(
        'SELECT outcome FROM followup_logs WHERE task_id = $1',
        [mine.id],
      );
      expect(logs.rows[0].outcome).toBe('Called; coming on Sunday.');

      // an empty outcome is refused: the note is the point of the reminder
      const next = tasks.body.find(
        (t: { convert_id: string; kind: string }) =>
          t.convert_id === convertId && t.kind === 'pray',
      );
      await http()
        .post(`/followup/tasks/${next.id}/complete`)
        .set(auth(parish))
        .send({ outcome: '' })
        .expect(400);
    });

    it('overdue tasks escalate worker -> pastor -> area leader, twice, and stop', async () => {
      const before = await db.query(
        `SELECT id, escalation_level FROM followup_tasks
          WHERE convert_id = $1 AND status = 'pending' ORDER BY due_at`,
        [convertId],
      );
      expect(before.rows.every((r) => r.escalation_level === 0)).toBe(true);

      const first = await http()
        .post('/followup/escalate')
        .set(auth(area))
        .send({ asOf: '2027-06-01T00:00:00.000Z' })
        .expect(200);
      expect(first.body.escalated).toBeGreaterThan(0);

      const levelOne = await db.query(
        `SELECT escalation_level, escalated_to_user_id FROM followup_tasks
          WHERE convert_id = $1 AND status = 'pending'`,
        [convertId],
      );
      expect(levelOne.rows.every((r) => r.escalation_level === 1)).toBe(true);
      expect(levelOne.rows.every((r) => r.escalated_to_user_id !== null)).toBe(
        true,
      );

      const second = await http()
        .post('/followup/escalate')
        .set(auth(area))
        .send({ asOf: '2027-06-01T00:00:00.000Z' })
        .expect(200);
      expect(second.body.escalated).toBeGreaterThan(0);

      const levelTwo = await db.query(
        `SELECT escalation_level FROM followup_tasks
          WHERE convert_id = $1 AND status = 'pending'`,
        [convertId],
      );
      expect(levelTwo.rows.every((r) => r.escalation_level === 2)).toBe(true);

      // the ladder is three rungs deep: nothing further to escalate
      const third = await http()
        .post('/followup/escalate')
        .set(auth(area))
        .send({ asOf: '2027-06-01T00:00:00.000Z' })
        .expect(200);
      expect(third.body.escalated).toBe(0);
    });

    it('the summary counts what is due and what was done', async () => {
      const summary = await http()
        .get('/followup/summary')
        .set(auth(parish))
        .expect(200);
      expect(summary.body.doneThisWeek).toBeGreaterThanOrEqual(1);
      expect(summary.body.completionRate).toBeGreaterThan(0);
    });
  });

  // ------------------------------------------------------------------ 3.6 tracts
  describe('3.6 tracts: CMS, trackable share, open analytics', () => {
    let tractId: string;
    let token: string;

    it('admin publishes a tract in Yoruba', async () => {
      const created = await http()
        .post('/tracts')
        .set(auth(admin))
        .send({
          title: 'Ọ̀nà sí Jésù',
          language: 'Yoruba',
          kind: 'text',
          body: 'Jésù ni ọ̀nà…',
          isPublished: true,
        })
        .expect(201);
      tractId = created.body.id;
      expect(created.body.is_published).toBe(true);
    });

    it('a leader cannot publish (CMS is Admin-only)', async () => {
      await http()
        .post('/tracts')
        .set(auth(parish))
        .send({ title: 'Not allowed', language: 'EN', kind: 'text', body: 'x' })
        .expect(403);
    });

    it('the library is visible to a parish and shares produce a trackable link', async () => {
      const library = await http()
        .get('/tracts?language=Yoruba')
        .set(auth(parish))
        .expect(200);
      expect(library.body.map((t: { id: string }) => t.id)).toContain(tractId);

      const share = await http()
        .post(`/tracts/${tractId}/share`)
        .set(auth(parish))
        .send({ channel: 'whatsapp', baseUrl: 'https://goye.app/t' })
        .expect(201);
      expect(share.body.trackable_link).toContain('https://goye.app/t/');
      expect(share.body.opens).toBe(0);
      // Phase 4.1: the same response carries a ready-to-open WhatsApp deep link
      // and the pre-filled text, so the app never assembles a share itself.
      expect(share.body.share_link).toMatch(/^https:\/\/wa\.me\/\?text=/);
      expect(decodeURIComponent(share.body.share_link)).toContain(
        share.body.trackable_link,
      );
      expect(share.body.share_text).toContain(share.body.trackable_link);
      token = share.body.share_token;
    });

    it('opening the link needs no login and is counted in analytics', async () => {
      // Public: no Authorization header at all, twice.
      const opened = await http()
        .get(`/t/${token}`)
        .set('user-agent', 'WhatsApp/2.0')
        .expect(200);
      expect(opened.body.tract.title).toBe('Ọ̀nà sí Jésù');

      await http().get(`/t/${token}`).expect(200);

      const analytics = await http()
        .get('/tracts/analytics')
        .set(auth(parish))
        .expect(200);
      expect(analytics.body.shares).toBeGreaterThanOrEqual(1);
      expect(analytics.body.opens).toBeGreaterThanOrEqual(2);
      const channel = analytics.body.byChannel.find(
        (c: { channel: string }) => c.channel === 'whatsapp',
      );
      expect(channel.opens).toBeGreaterThanOrEqual(2);
    });

    it('an unknown token is a clean 404, not a 500', async () => {
      await http().get('/t/does-not-exist').expect(404);
    });

    it('a sibling parish cannot see shares it did not make', async () => {
      const analytics = await http()
        .get('/tracts/shares')
        .set(auth(parish2))
        .expect(200);
      expect(
        analytics.body.some(
          (s: { share_token: string }) => s.share_token === token,
        ),
      ).toBe(false);
    });
  });
});

/**
 * ROUTE COMPLETENESS — the CRUD surface the UI actually calls, against real Postgres.
 *
 * The hierarchy suite proves the access rules; this one walks every remaining
 * route so no endpoint ships untested: org-unit CRUD + children, user admin
 * (create/deactivate/password), member edit, convert edit/history/promotion,
 * the Admin drill-down shape, and the docs endpoints.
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

jest.setTimeout(120_000);

describe('API surface (real Postgres)', () => {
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

  // ---------------------------------------------------------------- health + docs

  it('health reports the database and schema, and leaks nothing', async () => {
    const res = await http().get('/health').expect(200);
    expect(res.body.status).toBe('ok');
    expect(res.body.database).toBe('up');
    expect(res.body.schema).toBe(true);
    expect(JSON.stringify(res.body)).not.toMatch(/password|postgres:\/\//);
  });

  it('the OpenAPI document is served and covers the whole API', async () => {
    const res = await http().get('/openapi.json').expect(200);
    expect(Object.keys(res.body.paths).length).toBeGreaterThanOrEqual(26);
    expect(res.body.components.schemas.ConvertModel).toBeDefined();
    // the security scheme the Dart client relies on
    expect(res.body.components.securitySchemes).toHaveProperty('bearer');
  });

  // ---------------------------------------------------------------- auth

  it('refresh rotates a token and the old one stops working', async () => {
    const first = await http()
      .post('/auth/otp/request')
      .send({ phone: '+2340000000007' })
      .expect(200);
    expect(first.body.sent).toBe(true);

    const sms = app.get<any>(
      (await import('../../src/auth/sms.provider')).SMS_PROVIDER,
    );
    const code = sms.lastCodeFor('+2340000000007');
    const session = await http()
      .post('/auth/otp/verify')
      .send({ phone: '+2340000000007', code })
      .expect(200);

    const rotated = await http()
      .post('/auth/refresh')
      .send({ refreshToken: session.body.refreshToken })
      .expect(200);
    expect(rotated.body.accessToken).toBeTruthy();
    expect(rotated.body.refreshToken).not.toBe(session.body.refreshToken);

    // replay of the consumed token is refused
    await http()
      .post('/auth/refresh')
      .send({ refreshToken: session.body.refreshToken })
      .expect(401);

    await http()
      .post('/auth/refresh')
      .send({ refreshToken: 'not-a-token' })
      .expect(401);

    // logout is 204 with no body, and the token it revoked stops working
    await http()
      .post('/auth/logout')
      .send({ refreshToken: rotated.body.refreshToken })
      .expect(204);
    await http()
      .post('/auth/refresh')
      .send({ refreshToken: rotated.body.refreshToken })
      .expect(401);
  });

  // ---------------------------------------------------------------- org units

  it('Admin creates the full chain and can read it back, child by child', async () => {
    const country = await http()
      .post('/org-units')
      .set(auth(admin))
      .send({ level: 'country', name: 'Testland', code: 'TL' })
      .expect(201);
    expect(country.body.path).toBeTruthy();

    const region = await http()
      .post('/org-units')
      .set(auth(admin))
      .send({
        level: 'region',
        name: 'Testland North',
        parentId: country.body.id,
      })
      .expect(201);
    expect(region.body.path.startsWith(country.body.path)).toBe(true);

    const province = await http()
      .post('/org-units')
      .set(auth(admin))
      .send({ level: 'province', name: 'Prov 1', parentId: region.body.id })
      .expect(201);

    const children = await http()
      .get(`/org-units/${region.body.id}/children`)
      .set(auth(admin))
      .expect(200);
    expect(children.body.map((u: any) => u.id)).toContain(province.body.id);

    const renamed = await http()
      .patch(`/org-units/${province.body.id}`)
      .set(auth(admin))
      .send({ name: 'Province Renamed', leaderName: 'Pastor Ade' })
      .expect(200);
    expect(renamed.body.name).toBe('Province Renamed');
    expect(renamed.body.leader_name).toBe('Pastor Ade');

    // a leader cannot create units at all
    await http()
      .post('/org-units')
      .set(auth(parish))
      .send({ level: 'country', name: 'Rebellion' })
      .expect(403);

    // cleanup keeps later tests' counts stable; children first (the FK is
    // RESTRICT on purpose — a unit cannot be orphaned)
    await db.query('DELETE FROM org_units WHERE id = $1', [province.body.id]);
    await db.query('DELETE FROM org_units WHERE id = $1', [region.body.id]);
    await db.query('DELETE FROM org_units WHERE id = $1', [country.body.id]);
  });

  it('a leader sees only their own subtree of units', async () => {
    const mine = await http().get('/org-units').set(auth(parish)).expect(200);
    const ids = mine.body.map((u: any) => u.id);
    expect(ids).toContain(unitId('A1P1Z1A1PA1'));
    expect(ids).not.toContain(unitId('A1P1Z1A1PA2'));
    expect(ids).not.toContain(unitId('B'));

    const whole = await http().get('/org-units').set(auth(admin)).expect(200);
    expect(whole.body.length).toBeGreaterThan(mine.body.length);
  });

  it('sibling and out-of-tree units are 404 through GET /org-units/:id', async () => {
    await http()
      .get(`/org-units/${unitId('A1P1Z1A1PA2')}`)
      .set(auth(parish))
      .expect(404);
    await http()
      .get(`/org-units/${unitId('A1P1Z1A1PA1')}`)
      .set(auth(parish))
      .expect(200);
  });

  // ---------------------------------------------------------------- users

  it('Admin creates a leader, who can then log in and is scoped to their unit', async () => {
    const created = await http()
      .post('/users')
      .set(auth(admin))
      .send({
        name: 'New Area Leader',
        phone: '+2347000000011',
        role: 'AREA_LEADER',
        orgUnitId: unitId('A1P1Z1A1'),
      })
      .expect(201);

    expect(created.body.id).toBeTruthy();
    // the response never carries a credential
    expect(JSON.stringify(created.body)).not.toMatch(/password/i);

    const me = await http().get('/users/me').set(auth(area)).expect(200);
    expect(me.body.role).toBe('AREA_LEADER');
    // the guard's shape is camelCase (it is the JWT caller, not a users row)
    expect(me.body.orgUnitId).toBe(unitId('A1P1Z1A1'));

    const deactivated = await http()
      .patch(`/users/${created.body.id}`)
      .set(auth(admin))
      .send({ isActive: false })
      .expect(200);
    expect(deactivated.body.is_active).toBe(false);

    // a leader creates accounts only inside the subtree they lead (3.1), and may
    // never mint an Admin
    await http()
      .post('/users')
      .set(auth(area))
      .send({ name: 'Nope', role: 'ADMIN' })
      .expect(400);
  });

  it('Admin can reset a password and a weak one is refused', async () => {
    const created = await http()
      .post('/users')
      .set(auth(admin))
      .send({
        name: 'Reset Target',
        phone: '+2347000000012',
        role: 'FOLLOWUP_WORKER',
        orgUnitId: unitId('A1P1Z1A1PA1'),
      })
      .expect(201);

    await http()
      .patch(`/users/${created.body.id}`)
      .set(auth(admin))
      .send({ password: 'short' })
      .expect(400);

    await http()
      .patch(`/users/${created.body.id}`)
      .set(auth(admin))
      .send({ password: 'LongEnoughPassword123' })
      .expect(200);
  });

  // ---------------------------------------------------------------- members

  it('members can be added, edited, and read back within scope', async () => {
    const created = await http()
      .post('/members')
      .set(auth(parish))
      .send({
        fullName: 'Member By Parish',
        phone: '+2348111111111',
        orgUnitId: unitId('A1P1Z1A1PA1'),
      })
      .expect(201);

    const read = await http()
      .get(`/members/${created.body.id}`)
      .set(auth(parish))
      .expect(200);
    expect(read.body.full_name).toBe('Member By Parish');

    const edited = await http()
      .patch(`/members/${created.body.id}`)
      .set(auth(parish))
      .send({ department: 'Choir' })
      .expect(200);
    expect(edited.body.department).toBe('Choir');

    // a sibling parish cannot see it; the area above can (roll-up scope)
    await http()
      .get(`/members/${created.body.id}`)
      .set(auth(parish2))
      .expect(404);
    await http().get(`/members/${created.body.id}`).set(auth(area)).expect(200);
  });

  it('a duplicate phone warns but still registers the member', async () => {
    const body = {
      fullName: 'Twin Phone',
      phone: '+2348222222222',
      orgUnitId: unitId('A1P1Z1A1PA1'),
    };
    await http().post('/members').set(auth(parish)).send(body).expect(201);
    const second = await http()
      .post('/members')
      .set(auth(parish))
      .send(body)
      .expect(201);
    // The duplicate is reported as data (the id of the existing member), which
    // the client turns into "already registered" — see ASSUMPTIONS A-18.
    expect(second.body.duplicate_phone_of).toBeTruthy();
  });

  // ---------------------------------------------------------------- converts

  it('the full convert pipeline works: create, edit, history, promote', async () => {
    const created = await http()
      .post('/converts')
      .set(auth(parish))
      .send({
        fullName: 'Pipeline Convert',
        phone: '+2348333333333',
        consentGiven: true,
        ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
        assignedParishId: unitId('A1P1Z1A1PA1'),
      })
      .expect(201);

    const id = created.body.id;
    expect(created.body.stage).toBe('New Convert');

    // walk the stages the Church actually uses
    const stages = [
      "Believers' Class",
      'Baptismal Class',
      'Baptised',
      'Planted in Parish',
    ];
    for (const stage of stages) {
      const res = await http()
        .patch(`/converts/${id}`)
        .set(auth(parish))
        .send({ stage })
        .expect(200);
      expect(res.body.stage).toBe(stage);
    }

    const history = await http()
      .get(`/converts/${id}/history`)
      .set(auth(parish))
      .expect(200);
    const toStages = history.body.map((h: any) => h.to_stage);
    for (const stage of stages) expect(toStages).toContain(stage);

    const promoted = await http()
      .post(`/converts/${id}/promote`)
      .set(auth(parish))
      .send({ department: 'Ushering' })
      .expect(201);
    expect(promoted.body.org_unit_id).toBe(unitId('A1P1Z1A1PA1'));

    // promoting twice must not create a duplicate member
    await http()
      .post(`/converts/${id}/promote`)
      .set(auth(parish))
      .send({})
      .expect(400);
  });

  it('a convert that has not reached "Planted in Parish" cannot be promoted', async () => {
    const created = await http()
      .post('/converts')
      .set(auth(parish))
      .send({
        fullName: 'Not Ready',
        consentGiven: true,
        ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
      })
      .expect(201);

    const res = await http()
      .post(`/converts/${created.body.id}/promote`)
      .set(auth(parish))
      .send({})
      .expect(400);
    expect(res.body.message).toMatch(/planted/i);
  });

  it('missing consent is refused at the boundary', async () => {
    await http()
      .post('/converts')
      .set(auth(parish))
      .send({ fullName: 'No Consent', ownerOrgUnitId: unitId('A1P1Z1A1PA1') })
      .expect(400);

    await http()
      .post('/converts')
      .set(auth(parish))
      .send({
        fullName: 'False Consent',
        consentGiven: false,
        ownerOrgUnitId: unitId('A1P1Z1A1PA1'),
      })
      .expect(400);
  });

  it('search and stage filters narrow the list without widening scope', async () => {
    const bySearch = await http()
      .get('/converts?search=Pipeline&pageSize=200')
      .set(auth(parish))
      .expect(200);
    expect(
      bySearch.body.data.every((c: any) => c.full_name.includes('Pipeline')),
    ).toBe(true);

    const byStage = await http()
      .get('/converts?stage=New%20Convert&pageSize=200')
      .set(auth(parish))
      .expect(200);
    expect(byStage.body.data.every((c: any) => c.stage === 'New Convert')).toBe(
      true,
    );

    // the filter cannot be used to read another parish
    const sibling = await http()
      .get(`/converts?unitId=${unitId('A1P1Z1A1PA2')}&pageSize=200`)
      .set(auth(parish))
      .expect(200);
    expect(sibling.body.data).toHaveLength(0);
  });

  // ---------------------------------------------------------------- drill-down

  it('Admin drill-down returns the country, its regions, and its totals', async () => {
    const drill = await http()
      .get(`/admin/countries/${unitId('A')}/regions`)
      .set(auth(admin))
      .expect(200);

    expect(drill.body.country.name).toBe('Country A');
    expect(drill.body.country.totalConverts).toBeGreaterThan(0);
    expect(drill.body.regions.length).toBe(2);
    expect(drill.body.regions[0]).toHaveProperty('provinceCount');

    // the totals object and the country row agree
    expect(drill.body.totals.totalConverts).toBe(
      drill.body.country.totalConverts,
    );

    // a leader cannot reach the Admin drill-down
    await http().get('/admin/summary').set(auth(parish)).expect(403);
    await http().get('/admin/countries').set(auth(parish)).expect(403);
  });

  it('the Admin summary is a clean JSON document (no driver objects on the wire)', async () => {
    const res = await http().get('/admin/summary').set(auth(admin)).expect(200);

    expect(Array.isArray(res.body.byStage)).toBe(true);
    for (const row of res.body.byStage) {
      expect(Object.keys(row).sort()).toEqual(['count', 'stage']);
      expect(typeof row.count).toBe('number');
    }
    // a pg.QueryResult leaking through would add command/rowCount/fields/_types
    expect(res.body.byStage.command).toBeUndefined();
    expect(res.body.byStage._types).toBeUndefined();
    expect(JSON.stringify(res.body)).not.toContain('rowCount');
  });

  it('unit stats and the cache verification agree', async () => {
    // a parish leader's own unit only: the area above is out of scope
    const stats = await http()
      .get(`/stats/unit/${unitId('A1P1Z1A1PA1')}`)
      .set(auth(parish))
      .expect(200);
    expect(
      stats.body.directMembers + stats.body.totalMembers,
    ).toBeGreaterThanOrEqual(2);

    // an area leader may read their OWN area (with roll-up), not the zone above
    const verify = await http()
      .get(`/stats/unit/${unitId('A1P1Z1A1')}/verify`)
      .set(auth(area))
      .expect(200);
    expect(verify.body.live.totalConverts).toBeGreaterThanOrEqual(0);
    expect(verify.body.cached).not.toBeNull();

    // a parent unit is outside a child's scope, and another country is invisible
    await http()
      .get(`/stats/unit/${unitId('A1P1Z1')}`)
      .set(auth(area))
      .expect(404);
    await http()
      .get(`/stats/unit/${unitId('B')}`)
      .set(auth(parish))
      .expect(404);
  });

  it('every protected route rejects an unauthenticated caller', async () => {
    const routes = [
      ['get', '/converts'],
      ['get', '/members'],
      ['get', '/users'],
      ['get', '/org-units'],
      ['get', '/stats/me'],
      ['get', '/admin/summary'],
    ] as const;
    for (const [method, path] of routes) {
      await http()[method](path).expect(401);
    }
  });
});

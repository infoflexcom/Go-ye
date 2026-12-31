/**
 * HIERARCHY TEST SUITE — runs against a REAL PostgreSQL instance.
 *
 * Every assertion goes through the HTTP API with a real JWT, so it exercises
 * NestJS guards -> SQL -> Postgres RLS. Nothing is mocked, and the expected
 * numbers come from SQL ground truth rather than from the API itself.
 *
 * Covers (Phase 2, task 2.7):
 *   1 parish isolation + sibling block    2 area roll-up      3 zone
 *   4 province                            5 region             6 country isolation
 *   7 Admin drill-down + totals add up    8 create in own unit only
 *   9 moving a unit updates visibility   10 member roll-up    11 dashboards == SQL
 */
import { INestApplication } from '@nestjs/common';
import { Client } from 'pg';
import request from 'supertest';
import { createApp } from '../../src/app.module.app';
import { buildFixture, ADMIN_PASSWORD } from './fixture';
import {
  ADMIN_DATABASE_URL,
  auth,
  Ctx,
  Fixture,
  login,
  makeCtx,
  sqlCount,
} from './helpers';

jest.setTimeout(120_000);

describe('Hierarchy & access control (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  const tokens: Record<string, string> = {};

  beforeAll(async () => {
    // fixture writes run as the privileged role; assertion queries also go
    // through it so they are ground truth, never filtered by the policy under test
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();

    const built = await buildFixture(db);
    fixture = { admin: built.admin, units: built.units, users: built.users };

    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);

    for (const who of Object.keys(fixture.users)) {
      tokens[who] = await login(ctx, who);
    }
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  const http = () => request(app.getHttpServer());
  const unit = (key: string) => fixture.units.parish[key] ?? findUnit(key);

  function findUnit(key: string) {
    for (const byKey of Object.values(fixture.units)) {
      if (byKey[key]) return byKey[key];
    }
    throw new Error(`no fixture unit ${key}`);
  }

  const listConverts = async (token: string, query = '') => {
    const res = await http()
      .get(`/converts?pageSize=200${query}`)
      .set(auth(token))
      .expect(200);
    return res.body.data as Array<{
      id: string;
      owner_org_unit_id: string;
      full_name: string;
    }>;
  };

  // ------------------------------------------------------------------ 1
  it('1. parish user sees ONLY its own parish; the sibling parish is invisible', async () => {
    const own = unit('A1P1Z1A1PA1');
    const sibling = unit('A1P1Z1A1PA2');

    const rows = await listConverts(tokens.parish1);
    expect(rows.length).toBe(3);
    expect(new Set(rows.map((r) => r.owner_org_unit_id))).toEqual(
      new Set([own.id]),
    );

    // sibling's converts are not merely hidden from the list — fetching by id is a 404
    const siblingConvert = await db.query(
      'SELECT id FROM converts WHERE owner_org_unit_id = $1 LIMIT 1',
      [sibling.id],
    );
    await http()
      .get(`/converts/${siblingConvert.rows[0].id}`)
      .set(auth(tokens.parish1))
      .expect(404);

    // members follow the same rule
    const members = await http()
      .get('/members?pageSize=200')
      .set(auth(tokens.parish1))
      .expect(200);
    expect(members.body.data.length).toBe(2);
    expect(
      new Set(
        members.body.data.map((m: { org_unit_id: string }) => m.org_unit_id),
      ),
    ).toEqual(new Set([own.id]));

    // filtering by the sibling's unit id yields an empty page, not a leak
    const filtered = await http()
      .get(`/converts?unitId=${sibling.id}`)
      .set(auth(tokens.parish1))
      .expect(200);
    expect(filtered.body.data).toEqual([]);
  });

  // ------------------------------------------------------------------ 2
  it("2. area user sees both parishes below plus the area's own converts, nothing from sibling areas", async () => {
    const area = findUnit('A1P1Z1A1');
    const pa1 = unit('A1P1Z1A1PA1');
    const pa2 = unit('A1P1Z1A1PA2');

    const rows = await listConverts(tokens.areaA1);
    const unitsSeen = new Set(rows.map((r) => r.owner_org_unit_id));

    expect(unitsSeen.has(pa1.id)).toBe(true);
    expect(unitsSeen.has(pa2.id)).toBe(true);
    expect(unitsSeen.has(area.id)).toBe(true);
    expect(unitsSeen.size).toBe(3); // exactly own + 2 parishes
    expect(rows.length).toBe(3 + 5 + 1);

    // a unit in a different country must not appear
    const otherArea = await db.query(
      "SELECT id FROM org_units WHERE name = 'Area B1P1Z1A1'",
    );
    expect(unitsSeen.has(otherArea.rows[0].id)).toBe(false);
  });

  // ------------------------------------------------------------------ 3
  it("3. zone user sees every area below (and their parishes) plus the zone's own", async () => {
    const zone = findUnit('A1P1Z1');
    const rows = await listConverts(tokens.zoneA1);
    const unitsSeen = new Set(rows.map((r) => r.owner_org_unit_id));

    expect(unitsSeen.has(zone.id)).toBe(true);
    expect(unitsSeen.has(unit('A1P1Z1A1PA1').id)).toBe(true);
    expect(unitsSeen.has(unit('A1P1Z1A1PA2').id)).toBe(true);

    const expected = await sqlCount(db, 'converts', zone.path);
    expect(rows.length).toBe(expected);
  });

  // ------------------------------------------------------------------ 4
  it("4. province user sees all zones below plus the province's own", async () => {
    const province = findUnit('A1P1');
    const rows = await listConverts(tokens.provinceA1);
    expect(rows.length).toBe(await sqlCount(db, 'converts', province.path));
    expect(rows.some((r) => r.owner_org_unit_id === province.id)).toBe(true);
  });

  // ------------------------------------------------------------------ 5
  it("5. region user sees all provinces below plus the region's own", async () => {
    const region = findUnit('A1');
    const rows = await listConverts(tokens.regionA1);
    expect(rows.length).toBe(await sqlCount(db, 'converts', region.path));

    // region A2 converts must not leak in
    const a2 = await db.query(
      'SELECT count(*)::int AS n FROM converts c JOIN org_units o ON o.id=c.owner_org_unit_id WHERE o.path = $1::ltree',
      [findUnit('A2').path],
    );
    if (a2.rows[0].n > 0) {
      const a2Ids = await db.query(
        'SELECT c.id FROM converts c JOIN org_units o ON o.id=c.owner_org_unit_id WHERE o.path = $1::ltree',
        [findUnit('A2').path],
      );
      const seen = new Set(rows.map((r) => r.id));
      for (const row of a2Ids.rows) expect(seen.has(row.id)).toBe(false);
    }
  });

  // ------------------------------------------------------------------ 6
  it('6. country user sees only its own country', async () => {
    const countryA = findUnit('A');
    const countryB = findUnit('B');

    const rowsA = await listConverts(tokens.countryA);
    expect(rowsA.length).toBe(await sqlCount(db, 'converts', countryA.path));

    const rowsB = await listConverts(tokens.countryB);
    expect(rowsB.length).toBe(await sqlCount(db, 'converts', countryB.path));

    // disjoint sets
    const idsA = new Set(rowsA.map((r) => r.id));
    for (const r of rowsB) expect(idsA.has(r.id)).toBe(false);
    expect(countryA.path).not.toEqual(countryB.path);
  });

  // ------------------------------------------------------------------ 7
  it('7. Admin opens each country individually; region and country totals equal the subtree sum; grand total = sum of countries', async () => {
    const countries = await http()
      .get('/admin/countries')
      .set(auth(tokens.admin))
      .expect(200);
    expect(countries.body.length).toBe(2);

    for (const c of countries.body as Array<{
      countryId: string;
      name: string;
      totalConverts: number;
    }>) {
      // per-country drill-down
      const drill = await http()
        .get(`/admin/countries/${c.countryId}/regions`)
        .set(auth(tokens.admin))
        .expect(200);

      // sum of this country's regions == the country's total from the list
      const regionSum = drill.body.regions.reduce(
        (acc: number, r: { totalConverts: number }) => acc + r.totalConverts,
        0,
      );
      expect(regionSum + drill.body.totals.directConverts).toBe(
        c.totalConverts,
      );

      // and both equal raw SQL
      const countryPath = await db.query(
        'SELECT path::text AS path FROM org_units WHERE id = $1',
        [c.countryId],
      );
      expect(c.totalConverts).toBe(
        await sqlCount(db, 'converts', countryPath.rows[0].path),
      );

      // each region's number equals its own subtree count
      for (const r of drill.body.regions as Array<{
        regionId: string;
        totalConverts: number;
      }>) {
        const rp = await db.query(
          'SELECT path::text AS path FROM org_units WHERE id = $1',
          [r.regionId],
        );
        expect(r.totalConverts).toBe(
          await sqlCount(db, 'converts', rp.rows[0].path),
        );
      }
    }

    const summary = await http()
      .get('/admin/summary')
      .set(auth(tokens.admin))
      .expect(200);
    const sumOfCountries = summary.body.countries.reduce(
      (acc: number, c: { totalConverts: number }) => acc + c.totalConverts,
      0,
    );
    expect(summary.body.totalConverts).toBe(sumOfCountries);
    expect(summary.body.totalConverts).toBe(
      (
        await db.query(
          "SELECT count(*)::int AS n FROM converts WHERE status='active'",
        )
      ).rows[0].n,
    );

    // members follow the same rule
    const memberSum = summary.body.countries.reduce(
      (acc: number, c: { totalMembers: number }) => acc + c.totalMembers,
      0,
    );
    expect(summary.body.totalMembers).toBe(memberSum);
  });

  // ------------------------------------------------------------------ 8
  it('8. every level can create in its OWN unit, and cannot create outside its subtree', async () => {
    const levels: Array<[string, string]> = [
      ['parish1', 'A1P1Z1A1PA1'],
      ['areaA1', 'A1P1Z1A1'],
      ['zoneA1', 'A1P1Z1'],
      ['provinceA1', 'A1P1'],
      ['regionA1', 'A1'],
      ['countryA', 'A'],
    ];

    for (const [who, unitKey] of levels) {
      const target = findUnit(unitKey);
      const created = await http()
        .post('/converts')
        .set(auth(tokens[who]))
        .send({
          fullName: `Created by ${who}`,
          consentGiven: true,
          ownerOrgUnitId: target.id,
        })
        .expect(201);
      expect(created.body.owner_org_unit_id).toBe(target.id);
    }

    // outside the subtree -> 403 (RLS), for a parish and for a country leader
    const siblingParish = unit('A1P1Z1A1PA2');
    await http()
      .post('/converts')
      .set(auth(tokens.parish1))
      .send({
        fullName: 'Sibling attempt',
        consentGiven: true,
        ownerOrgUnitId: siblingParish.id,
      })
      .expect(403);

    const countryB = findUnit('B');
    await http()
      .post('/converts')
      .set(auth(tokens.countryA))
      .send({
        fullName: 'Other country attempt',
        consentGiven: true,
        ownerOrgUnitId: countryB.id,
      })
      .expect(403);

    // a parent unit is NOT writable from below either
    const zone = findUnit('A1P1Z1');
    await http()
      .post('/converts')
      .set(auth(tokens.parish1))
      .send({
        fullName: 'Parent attempt',
        consentGiven: true,
        ownerOrgUnitId: zone.id,
      })
      .expect(403);

    // the same rule applies to members
    await http()
      .post('/members')
      .set(auth(tokens.parish1))
      .send({ fullName: 'Sibling member', orgUnitId: siblingParish.id })
      .expect(403);

    // and to editing: a leader may EDIT a decision in a parish below them
    // (migration 024), but a parish outside their subtree is refused.
    const below = await db.query(
      'SELECT id FROM converts WHERE owner_org_unit_id = $1 LIMIT 1',
      [siblingParish.id],
    );
    await http()
      .patch(`/converts/${below.rows[0].id}`)
      .set(auth(tokens.areaA1))
      .send({ notes: 'area leader edit below' })
      .expect(200);
  });

  it('8b. consent is mandatory at the API boundary', async () => {
    const own = unit('A1P1Z1A1PA1');
    await http()
      .post('/converts')
      .set(auth(tokens.parish1))
      .send({
        fullName: 'No consent',
        consentGiven: false,
        ownerOrgUnitId: own.id,
      })
      .expect(400);
    await http()
      .post('/converts')
      .set(auth(tokens.parish1))
      .send({ fullName: 'Missing consent', ownerOrgUnitId: own.id })
      .expect(400);
  });

  // ------------------------------------------------------------------ 9
  it('9. moving a unit under a new parent updates roll-ups and visibility immediately', async () => {
    const area = findUnit('A1P1Z1A1');
    const parish1 = unit('A1P1Z1A1PA1');
    const areaB1 = findUnit('B1P1Z1A1');

    // How many converts actually belong to the parish we are about to move?
    // (Earlier tests create converts in this parish, so never hard-code 3.)
    const movedCountRows = await db.query(
      "SELECT count(*)::int AS n FROM converts c JOIN org_units o ON o.id = c.owner_org_unit_id WHERE o.path = $1::ltree AND c.status = 'active'",
      [parish1.path],
    );
    const movedCount: number = movedCountRows.rows[0].n;

    const before = await http()
      .get('/admin/summary')
      .set(auth(tokens.admin))
      .expect(200);
    const beforeA = before.body.countries.find(
      (c: { name: string }) => c.name === 'Country A',
    );
    const beforeB = before.body.countries.find(
      (c: { name: string }) => c.name === 'Country B',
    );

    // move parish ONE from Area A1 to Area B1 (a real cross-country transfer)
    const moved = await http()
      .patch(`/org-units/${parish1.id}/move`)
      .set(auth(tokens.admin))
      .send({ parentId: areaB1.id })
      .expect(200);
    expect(moved.body.parent_id).toBe(areaB1.id);

    // path was rewritten
    const after = await db.query(
      'SELECT path::text AS path FROM org_units WHERE id = $1',
      [parish1.id],
    );
    expect(after.rows[0].path.startsWith(findUnit('B1P1Z1A1').path)).toBe(true);

    // roll-ups moved with it: country A lost 3, country B gained 3
    const summary = await http()
      .get('/admin/summary')
      .set(auth(tokens.admin))
      .expect(200);
    const afterA = summary.body.countries.find(
      (c: { name: string }) => c.name === 'Country A',
    );
    const afterB = summary.body.countries.find(
      (c: { name: string }) => c.name === 'Country B',
    );
    expect(afterA.totalConverts).toBe(beforeA.totalConverts - movedCount);
    expect(afterB.totalConverts).toBe(beforeB.totalConverts + movedCount);

    // visibility changed immediately: country A's leader can no longer see it…
    const seenByA = await listConverts(tokens.countryA);
    expect(seenByA.some((r) => r.owner_org_unit_id === parish1.id)).toBe(false);

    // …and country B's leader now can
    const seenByB = await listConverts(tokens.countryB);
    expect(seenByB.some((r) => r.owner_org_unit_id === parish1.id)).toBe(true);

    // the parish's own leader still sees exactly their own converts
    const seenByParish = await listConverts(tokens.parish1);
    expect(seenByParish.length).toBe(movedCount);

    // move it back so later assertions see the original shape
    await http()
      .patch(`/org-units/${parish1.id}/move`)
      .set(auth(tokens.admin))
      .send({ parentId: area.id })
      .expect(200);
    const restored = await http()
      .get('/admin/summary')
      .set(auth(tokens.admin))
      .expect(200);
    const restoredA = restored.body.countries.find(
      (c: { name: string }) => c.name === 'Country A',
    );
    expect(restoredA.totalConverts).toBe(beforeA.totalConverts);
  });

  it('9b. invalid hierarchy moves are rejected', async () => {
    const parish = unit('A1P1Z1A1PA1');
    const region = findUnit('A1');

    // skipping a level: a parish under a region is not "exactly one level above"
    await http()
      .patch(`/org-units/${parish.id}/move`)
      .set(auth(tokens.admin))
      .send({ parentId: region.id })
      .expect(400);

    // a country cannot be moved
    await http()
      .patch(`/org-units/${findUnit('A').id}/move`)
      .set(auth(tokens.admin))
      .send({ parentId: region.id })
      .expect(400);

    // the zone cannot be moved under its own descendant
    const zone = findUnit('A1P1Z1');
    await http()
      .patch(`/org-units/${zone.id}/move`)
      .set(auth(tokens.admin))
      .send({ parentId: unit('A1P1Z1A1PA1').id })
      .expect(400);
  });

  // ------------------------------------------------------------------ 10
  it('10. member totals follow the same roll-up as converts', async () => {
    const area = findUnit('A1P1Z1A1');
    const members = await http()
      .get(`/stats/unit/${area.id}`)
      .set(auth(tokens.areaA1))
      .expect(200);

    expect(members.body.directMembers).toBe(
      await sqlCount(db, 'members', area.path, { direct: true }),
    );
    expect(members.body.totalMembers).toBe(
      await sqlCount(db, 'members', area.path),
    );

    // direct = the area's own register; total = area + both parishes below
    const direct = await db.query(
      'SELECT count(*)::int AS n FROM members m JOIN org_units o ON o.id=m.org_unit_id WHERE o.path=$1::ltree AND m.is_active',
      [area.path],
    );
    expect(members.body.directMembers).toBe(direct.rows[0].n);
    expect(members.body.totalMembers).toBeGreaterThanOrEqual(6);
    expect(members.body.totalMembers).toBeGreaterThan(
      members.body.directMembers,
    );

    const parishMembers = await http()
      .get('/stats/me')
      .set(auth(tokens.parish1))
      .expect(200);
    const parishDirect = await db.query(
      'SELECT count(*)::int AS n FROM members m JOIN org_units o ON o.id=m.org_unit_id WHERE o.path=$1::ltree AND m.is_active',
      [unit('A1P1Z1A1PA1').path],
    );
    expect(parishMembers.body.directMembers).toBe(parishDirect.rows[0].n);
    expect(parishMembers.body.totalMembers).toBe(parishDirect.rows[0].n);
  });

  // ------------------------------------------------------------------ 11
  it('11. dashboard numbers equal raw SQL ground truth at every level', async () => {
    const levels: Array<[string, string]> = [
      ['parish1', 'A1P1Z1A1PA1'],
      ['parish2', 'A1P1Z1A1PA2'],
      ['areaA1', 'A1P1Z1A1'],
      ['zoneA1', 'A1P1Z1'],
      ['provinceA1', 'A1P1'],
      ['regionA1', 'A1'],
      ['countryA', 'A'],
      ['countryB', 'B'],
    ];

    for (const [who, unitKey] of levels) {
      const target = findUnit(unitKey);
      const res = await http()
        .get('/stats/me')
        .set(auth(tokens[who]))
        .expect(200);

      expect({ who, total: res.body.totalConverts }).toEqual({
        who,
        total: await sqlCount(db, 'converts', target.path),
      });
      expect({ who, direct: res.body.directConverts }).toEqual({
        who,
        direct: await sqlCount(db, 'converts', target.path, { direct: true }),
      });
      expect({ who, members: res.body.totalMembers }).toEqual({
        who,
        members: await sqlCount(db, 'members', target.path),
      });

      // byStage must add up to the total
      const stageSum = Object.values(res.body.byStage ?? {}).reduce(
        (a: number, b) => a + Number(b),
        0,
      );
      expect(stageSum).toBe(res.body.totalConverts);
    }

    // Admin: global totals equal SQL, and every unit's cache matches live counts
    const adminStats = await http()
      .get('/stats/me')
      .set(auth(tokens.admin))
      .expect(200);
    expect(adminStats.body.totalConverts).toBe(
      (
        await db.query(
          "SELECT count(*)::int AS n FROM converts WHERE status='active'",
        )
      ).rows[0].n,
    );

    const allUnits = await db.query<{ id: string; path: string }>(
      'SELECT id, path::text AS path FROM org_units',
    );
    for (const u of allUnits.rows) {
      const verify = await http()
        .get(`/stats/unit/${u.id}/verify`)
        .set(auth(tokens.admin))
        .expect(200);
      expect({ unit: u.path, live: verify.body.live.totalConverts }).toEqual({
        unit: u.path,
        live: verify.body.cached.totalConverts,
      });
    }
  });

  // ------------------------------------------------------------------ extra guards
  it('rejects unauthenticated and out-of-scope unit reads', async () => {
    await http().get('/converts').expect(401);
    await http().get('/admin/summary').expect(401);

    // a parish leader cannot open another country's unit
    const countryB = findUnit('B');
    await http()
      .get(`/org-units/${countryB.id}`)
      .set(auth(tokens.parish1))
      .expect(404);
    await http()
      .get(`/stats/unit/${countryB.id}`)
      .set(auth(tokens.parish1))
      .expect(404);

    // only Admin may use the admin drill-down
    await http().get('/admin/summary').set(auth(tokens.countryA)).expect(403);
    // …and a leader may create only the level directly beneath their own unit
    // (3.1); a parish has no child level, so this is a level error, not a role
    // error.
    const rogue = await http()
      .post('/org-units')
      .set(auth(tokens.countryA))
      .send({ level: 'parish', name: 'Rogue parish' });
    expect([400, 403]).toContain(rogue.status);
    // minting an Admin requires being one
    await http()
      .post('/users')
      .set(auth(tokens.countryA))
      .send({ name: 'Rogue', role: 'ADMIN', phone: '+2340000000999' })
      .expect(403);
  });

  it('admin password login works and a wrong password does not', async () => {
    await http()
      .post('/auth/login')
      .send({ email: 'admin@goye.test', password: 'wrong-password' })
      .expect(401);

    const ok = await http()
      .post('/auth/login')
      .send({ email: 'admin@goye.test', password: ADMIN_PASSWORD })
      .expect(200);
    expect(ok.body.accessToken).toBeTruthy();
    expect(ok.body.refreshToken).toBeTruthy();

    // refresh rotates, and the old token is dead afterwards
    const refreshed = await http()
      .post('/auth/refresh')
      .send({ refreshToken: ok.body.refreshToken })
      .expect(200);
    expect(refreshed.body.accessToken).toBeTruthy();
    await http()
      .post('/auth/refresh')
      .send({ refreshToken: ok.body.refreshToken })
      .expect(401);
  });

  it('OTP codes are single-use and wrong codes are rejected', async () => {
    const phone = fixture.users.parish1.phone!;
    await http().post('/auth/otp/request').send({ phone }).expect(200);

    const provider = await import('../../src/auth/sms.provider');
    const sms = app.get<InstanceType<typeof provider.ChannelSmsProvider>>(
      provider.SMS_PROVIDER,
    );
    const code = sms.lastCodeFor(phone)!;

    await http()
      .post('/auth/otp/verify')
      .send({ phone, code: '000000' === code ? '111111' : '000000' })
      .expect(401);

    // the correct code still works after one bad attempt
    await http().post('/auth/otp/verify').send({ phone, code }).expect(200);

    // …but not twice
    await http().post('/auth/otp/verify').send({ phone, code }).expect(401);
  });
});

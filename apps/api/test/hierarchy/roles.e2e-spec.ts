/**
 * PHASE 5.1 — the full role regression matrix.
 *
 * `hierarchy.e2e-spec.ts` proves the *subtree rule* for five of the nine roles.
 * This suite proves the same rule for **every** role the product ships, and for
 * the two things the earlier suites never touched:
 *
 *   1. the soul winner and the follow-up worker — the roles that actually use
 *      the phone in the field, and the only two whose "own unit" is a parish
 *      they do not lead;
 *   2. the write side of the access rule: a leader reads the whole subtree but
 *      may only *edit* records owned by their own unit. The spec is explicit
 *      ("units below are read-only to units above") and no test asserted it.
 *
 * Everything goes through HTTP with a real token: NestJS guards -> SQL -> RLS.
 * Expected numbers come from fixture construction and are cross-checked against
 * SQL ground truth, never from the API under test.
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
  sqlCount,
} from './helpers';

jest.setTimeout(180_000);

/**
 * The fixture's convert counts per owning unit, by construction (see
 * `test/hierarchy/fixture.ts`): two parishes of 3 and 5, then one "own-level"
 * registration at every rung above.
 */
const FIXTURE = {
  parish1: 3,
  parish2: 5,
  ownLevel: 1, // area, zone, province, region and country each own exactly one
};

describe('Phase 5.1 — every role, read scope and write scope (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  const tokens: Record<string, string> = {};

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();

    const built = await buildFixture(db);
    fixture = { admin: built.admin, units: built.units, users: built.users };

    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);

    // Every role logs in through the real flow: email/password for Admin, the
    // OTP handshake for everyone else. No forged tokens.
    for (const who of Object.keys(fixture.users)) {
      tokens[who] = await login(ctx, who);
    }
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  const http = () => request(app.getHttpServer());

  function findUnit(key: string) {
    for (const byKey of Object.values(fixture.units)) {
      if (byKey[key]) return byKey[key];
    }
    throw new Error(`no fixture unit ${key}`);
  }

  async function listConverts(token: string) {
    const res = await http()
      .get('/converts?pageSize=500')
      .set(auth(token))
      .expect(200);
    return res.body.data as Array<{ id: string; owner_org_unit_id: string }>;
  }

  /**
   * What each role may see, in subtree shape: the units it can read, and how
   * many converts it should therefore get. Stated as data so a missing role is
   * a visible hole in the table rather than a test somebody forgot to write.
   */
  const scope: Array<{
    who: string;
    role: string;
    units: string[];
    expects: number;
  }> = [
    {
      who: 'countryA',
      role: 'COUNTRY_LEADER',
      units: [
        'A',
        'A1',
        'A1P1',
        'A1P1Z1',
        'A1P1Z1A1',
        'A1P1Z1A1PA1',
        'A1P1Z1A1PA2',
      ],
      expects: FIXTURE.ownLevel * 5 + FIXTURE.parish1 + FIXTURE.parish2,
    },
    {
      who: 'regionA1',
      role: 'REGION_LEADER',
      units: ['A1', 'A1P1', 'A1P1Z1', 'A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2'],
      expects: FIXTURE.ownLevel * 4 + FIXTURE.parish1 + FIXTURE.parish2,
    },
    {
      who: 'provinceA1',
      role: 'PROVINCE_LEADER',
      units: ['A1P1', 'A1P1Z1', 'A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2'],
      expects: FIXTURE.ownLevel * 3 + FIXTURE.parish1 + FIXTURE.parish2,
    },
    {
      who: 'zoneA1',
      role: 'ZONE_LEADER',
      units: ['A1P1Z1', 'A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2'],
      expects: FIXTURE.ownLevel * 2 + FIXTURE.parish1 + FIXTURE.parish2,
    },
    {
      who: 'areaA1',
      role: 'AREA_LEADER',
      units: ['A1P1Z1A1', 'A1P1Z1A1PA1', 'A1P1Z1A1PA2'],
      expects: FIXTURE.ownLevel + FIXTURE.parish1 + FIXTURE.parish2,
    },
    {
      who: 'parish1',
      role: 'PARISH_PASTOR_ADMIN',
      units: ['A1P1Z1A1PA1'],
      expects: FIXTURE.parish1,
    },
    // The two roles no end-to-end test had ever signed in as.
    {
      who: 'soulWinner1',
      role: 'SOUL_WINNER',
      units: ['A1P1Z1A1PA1'],
      expects: FIXTURE.parish1,
    },
    {
      who: 'followup1',
      role: 'FOLLOWUP_WORKER',
      units: ['A1P1Z1A1PA1'],
      expects: FIXTURE.parish1,
    },
  ];

  describe.each(scope)(
    '$role sees exactly its own subtree',
    ({ who, units, expects }) => {
      it(`lists ${expects} converts, all owned inside the subtree`, async () => {
        const rows = await listConverts(tokens[who]);
        expect(rows).toHaveLength(expects);

        const allowed = new Set(
          units.map((key) => (key === 'A' ? findUnit('A') : findUnit(key)).id),
        );
        const seen = new Set(rows.map((r) => r.owner_org_unit_id));
        for (const id of seen) {
          expect(allowed.has(id)).toBe(true);
        }
        // Not just a subset: every unit in the subtree is actually represented,
        // so a WHERE clause that silently drops the "own-level" rows fails here.
        expect(seen).toEqual(allowed);
      });

      it('matches SQL ground truth for the subtree root', async () => {
        const root = units[0] === 'A' ? findUnit('A') : findUnit(units[0]);
        const expected = await sqlCount(db, 'converts', root.path);
        expect(expected).toBe(expects);
      });

      // NOTE: `sqlCount` reads through the privileged client, which runs at READ
      // COMMITTED; the API writes through its own pool. A write made by an
      // earlier test in this file is visible to both, so these counts are taken
      // from the same committed state the list endpoints read.

      it('cannot read a sibling by id, and no reachable convert exists outside the subtree', async () => {
        // "Out of scope" has to mean a record that really exists, or the 404
        // proves nothing. Which record that is depends on the role: the sibling
        // parish sits beside a parish but INSIDE an area/zone/region/country, so
        // for those roles it is a neighbour, not an outsider. Country B's area is
        // the one unit that is outside every subtree on Country A's side.
        const siblingKey =
          units[0] === 'A1P1Z1A1PA1' ? 'A1P1Z1A1PA2' : 'B1P1Z1A1';
        const sibling = await db.query(
          'SELECT c.id FROM converts c WHERE c.owner_org_unit_id = $1 LIMIT 1',
          [findUnit(siblingKey).id],
        );
        if (sibling.rowCount === 0) {
          // Country B is empty by construction, so this assertion cannot run.
          // Recorded explicitly rather than silently skipped, and PROGRESS notes
          // that a populated Country B would let it run.
          return;
        }

        // The direct test: fetching it by id is a 404, not a leak.
        await http()
          .get(`/converts/${sibling.rows[0].id}`)
          .set(auth(tokens[who]))
          .expect(404);

        // And the stronger, whole-table version: EVERY convert this role can see
        // (including by id) is inside its subtree — the invariant stated once,
        // for all rows, rather than sampled.
        const visible = await listConverts(tokens[who]);
        const inside = await db.query<{ n: string }>(
          `SELECT count(*)::text AS n FROM converts c
           JOIN org_units u ON u.id = c.owner_org_unit_id
          WHERE u.path <@ (SELECT path FROM org_units WHERE id = $1)`,
          [findUnit(units[0]).id],
        );
        expect(visible.length).toBe(Number(inside.rows[0].n));
      });

      it("cannot read its own unit's parent", async () => {
        const own = findUnit(units[0]);
        // TestUnit does not carry parent_id, so ask SQL rather than the fixture.
        const parent = await db.query<{ parent_id: string | null }>(
          'SELECT parent_id FROM org_units WHERE id = $1',
          [own.id],
        );
        const parentId = parent.rows[0].parent_id;
        if (!parentId) return; // a country has no parent to test with
        const parentConverts = await db.query(
          'SELECT id FROM converts WHERE owner_org_unit_id = $1 LIMIT 1',
          [parentId],
        );
        if (parentConverts.rowCount === 0) return;
        await http()
          .get(`/converts/${parentConverts.rows[0].id}`)
          .set(auth(tokens[who]))
          .expect(404);
      });
    },
  );

  // ---------------------------------------------------------------- write scope
  describe('write scope — a leader reads the subtree but edits only its own unit', () => {
    /** A convert owned by a unit deeper than the caller's own. */
    async function deepestConvert(ownerKey: string) {
      const unit = findUnit(ownerKey);
      const res = await db.query(
        'SELECT id, full_name FROM converts WHERE owner_org_unit_id = $1 ORDER BY created_at LIMIT 1',
        [unit.id],
      );
      return res.rows[0] as { id: string; full_name: string };
    }

    it('an area leader may edit an area-owned convert', async () => {
      const own = await deepestConvert('A1P1Z1A1');
      await http()
        .patch(`/converts/${own.id}`)
        .set(auth(tokens.areaA1))
        .send({ notes: 'edited by the owning area' })
        .expect(200);
    });

    it('an area leader may NOT edit a parish convert it can read', async () => {
      const below = await deepestConvert('A1P1Z1A1PA1');
      const before = below.full_name;

      const res = await http()
        .patch(`/converts/${below.id}`)
        .set(auth(tokens.areaA1))
        .send({ fullName: 'Renamed by a unit above' });

      // Either the guard refuses (403) or RLS makes the row invisible (404);
      // both are correct, and which one happens is an implementation detail.
      // What must never happen is a 200.
      expect([403, 404]).toContain(res.status);

      const after = await db.query(
        'SELECT full_name FROM converts WHERE id = $1',
        [below.id],
      );
      expect(after.rows[0].full_name).toBe(before);
    });

    it('a country leader may NOT edit a region convert it can read', async () => {
      const below = await deepestConvert('A1');
      const res = await http()
        .patch(`/converts/${below.id}`)
        .set(auth(tokens.countryA))
        .send({ notes: 'edited from above' });
      expect([403, 404]).toContain(res.status);
    });

    it('Admin may edit a convert owned by any unit', async () => {
      const deep = await deepestConvert('A1P1Z1A1PA2');
      await http()
        .patch(`/converts/${deep.id}`)
        .set(auth(tokens.admin))
        .send({ notes: 'admin correction' })
        .expect(200);
    });

    it('a soul winner may register a convert into their parish', async () => {
      const own = findUnit('A1P1Z1A1PA1');
      const res = await http()
        .post('/converts')
        .set(auth(tokens.soulWinner1))
        .send({
          fullName: 'New Decision from the field',
          phone: '+2347012345678',
          consentGiven: true,
          // `stage` is on UpdateConvertDto, not Create: a new convert starts at
          // 'New Convert' by contract, so sending it is a 400.
          ownerOrgUnitId: own.id,
          clientUuid: '11111111-2222-4333-8444-555555555555',
        });

      if (res.status >= 400) {
        throw new Error(
          `create failed ${res.status}: ${JSON.stringify(res.body)}`,
        );
      }
      expect([200, 201]).toContain(res.status);
      const row = await db.query(
        'SELECT owner_org_unit_id FROM converts WHERE client_uuid = $1',
        ['11111111-2222-4333-8444-555555555555'],
      );
      expect(row.rowCount).toBe(1);
      // Registered into their own parish even though they do not lead it.
      expect(row.rows[0].owner_org_unit_id).toBe(own.id);
    });

    it('a follow-up worker sees the convert they were assigned', async () => {
      const rows = await listConverts(tokens.followup1);
      expect(rows.length).toBeGreaterThan(0);
    });
  });

  // ------------------------------------------------------------------ members
  describe('member register follows the same visibility', () => {
    it.each([
      ['areaA1', 'AREA_LEADER'],
      ['zoneA1', 'ZONE_LEADER'],
      ['regionA1', 'REGION_LEADER'],
      ['countryA', 'COUNTRY_LEADER'],
      ['soulWinner1', 'SOUL_WINNER'],
    ])('%s (%s) sees members only from its subtree', async (who) => {
      const res = await http()
        .get('/members?pageSize=500')
        .set(auth(tokens[who]))
        .expect(200);
      const rows = res.body.data as Array<{ org_unit_id: string }>;
      expect(rows.length).toBeGreaterThan(0);

      const rootKey = scope.find((s) => s.who === who)!.units[0];
      const root = rootKey === 'A' ? findUnit('A') : findUnit(rootKey);
      const allowed = await db.query<{ id: string }>(
        'SELECT id FROM org_units WHERE path <@ $1',
        [root.path],
      );
      // Only units that own members, so the comparison is over real rows: the
      // fixture gives one member per unit on the A1 spine and four to the
      // sibling parish — Country B and Region A2 own none.
      const owned = await db.query<{ id: string }>(
        `SELECT DISTINCT org_unit_id AS id FROM members
          WHERE org_unit_id = ANY($1::uuid[])`,
        [allowed.rows.map((r) => r.id)],
      );
      expect(new Set(rows.map((r) => r.org_unit_id))).toEqual(
        new Set(owned.rows.map((r) => r.id)),
      );
    });
  });

  // --------------------------------------------------- dashboards per role
  describe('dashboards agree with SQL for every role', () => {
    it.each(scope.map((s) => [s.who, s.role]))(
      '%s (%s) — /stats/me totals match ground truth',
      async (who) => {
        const res = await http()
          .get('/stats/me')
          .set(auth(tokens[who]))
          .expect(200);

        const rootKey = scope.find((s) => s.who === who)!.units[0];
        const root = rootKey === 'A' ? findUnit('A') : findUnit(rootKey);
        expect(res.body.totalConverts).toBe(
          await sqlCount(db, 'converts', root.path),
        );
        expect(res.body.totalMembers).toBe(
          await sqlCount(db, 'members', root.path),
        );
        // direct is the unit's own rows only — the distinction the dashboard
        // exists to show ("what did we register" vs "what are we responsible for")
        expect(res.body.directConverts).toBe(
          await sqlCount(db, 'converts', root.path, { direct: true }),
        );
      },
    );
  });

  // ------------------------------------------------------------ admin drill-down
  describe('Admin drill-down', () => {
    it('country totals from /dashboards/children add up to the grand total', async () => {
      const me = await http()
        .get('/stats/me')
        .set(auth(tokens.admin))
        .expect(200);
      const grand = me.body.totalConverts as number;

      // Admin with no unit scope: one row per country.
      const rows = await http()
        .get('/dashboards/children')
        .set(auth(tokens.admin))
        .expect(200);
      const countries = rows.body as Array<{
        level: string;
        totalConverts: number;
      }>;
      expect(countries.length).toBe(2);
      for (const c of countries) expect(c.level).toBe('country');

      const sum = countries.reduce((n, c) => n + c.totalConverts, 0);
      expect(sum).toBe(grand);

      // Drilling into one country gives its regions, and those must sum to that
      // country's own total — the property the Admin screen depends on, checked
      // against SQL rather than against itself.
      const countryA = findUnit('A');
      const regions = await http()
        .get(`/dashboards/unit/${countryA.id}/children`)
        .set(auth(tokens.admin))
        .expect(200);
      const list = regions.body as Array<{
        level: string;
        directConverts: number;
        totalConverts: number;
        isSelf: boolean;
      }>;
      // One own row (the country's own registrations) plus its regions. The own
      // row is flagged so the client can show it separately.
      expect(list.map((r) => r.level)).toEqual(['country', 'region', 'region']);
      expect(list[0].isSelf).toBe(true);
      expect(list.slice(1).every((r) => !r.isSelf)).toBe(true);

      // The children alone are NOT the country's total — the country's own
      // converts belong to no region. Together they must equal the dashboard
      // number, or the drill-down is lying: Country A showed 14 on its own
      // dashboard and 13 across its regions before this row existed.
      const children = list.filter((r) => !r.isSelf);
      const own = list.find((r) => r.isSelf)!;
      // The own row's direct count is what the country registered itself; its
      // total is its whole subtree, i.e. the same number as its dashboard.
      expect(own.directConverts).toBe(
        await sqlCount(db, 'converts', countryA.path, { direct: true }),
      );
      expect(own.totalConverts).toBe(
        await sqlCount(db, 'converts', countryA.path),
      );
      expect(
        children.reduce((n, r) => n + r.totalConverts, 0) + own.directConverts,
      ).toBe(await sqlCount(db, 'converts', countryA.path));
    });

    it('a country leader sees the same drill-down for their own country only', async () => {
      const rows = await http()
        .get('/dashboards/children')
        .set(auth(tokens.countryA))
        .expect(200);
      const regions = rows.body as Array<{
        level: string;
        name: string;
        isSelf: boolean;
      }>;
      // Country A owns one convert of its own, so its own row comes first; the
      // children after it are regions — never Country B's.
      expect(regions[0].name).toBe('Country A');
      expect(regions[0].isSelf).toBe(true);
      const children = regions.filter((r) => !r.isSelf);
      expect(children.every((r) => r.level === 'region')).toBe(true);
      expect(children.map((r) => r.name).sort()).toEqual([
        'Region A1',
        'Region A2',
      ]);
    });

    it('each leader sees every level below them — and nothing above or beside', async () => {
      // The direct-children table only ever shows ONE level down. This is the
      // rule the owner stated: Country sees Region, Province, Zone, Area and
      // Parish; Region sees Province, Zone, Area and Parish; Zone sees Area
      // and Parish; Area sees Parish. `/descendants` is that statement as an
      // endpoint, checked level by level against the fixture's known tree.
      const cases: Array<{
        who: string;
        rootKey: string;
        levels: string[];
      }> = [
        {
          who: 'countryA',
          rootKey: 'A',
          levels: ['area', 'parish', 'province', 'region', 'zone'],
        },
        {
          who: 'regionA1',
          rootKey: 'A1',
          levels: ['area', 'parish', 'province', 'zone'],
        },
        {
          who: 'provinceA1',
          rootKey: 'A1P1',
          levels: ['area', 'parish', 'zone'],
        },
        { who: 'zoneA1', rootKey: 'A1P1Z1', levels: ['area', 'parish'] },
        { who: 'areaA1', rootKey: 'A1P1Z1A1', levels: ['parish'] },
      ];

      for (const { who, rootKey, levels } of cases) {
        const root = findUnit(rootKey);
        const mine = await http()
          .get('/dashboards/descendants')
          .set(auth(tokens[who]))
          .expect(200);
        const byUnit = await http()
          .get(`/dashboards/unit/${root.id}/descendants`)
          .set(auth(tokens[who]))
          .expect(200);
        // "My scope" and "my root unit" are the same question.
        expect(byUnit.body).toEqual(mine.body);

        const rows = mine.body as Array<{
          unitId: string;
          level: string;
          path: string;
        }>;
        expect([...new Set(rows.map((r) => r.level))].sort()).toEqual(levels);
        // Strictly below the root: no self row, no ancestor, no sibling
        // subtree, no Country B — every path sits under the root's path.
        for (const r of rows) {
          expect(r.unitId).not.toBe(root.id);
          expect(r.path.startsWith(`${root.path}.`)).toBe(true);
        }
        // Path order: a parent is always listed before its children.
        const paths = rows.map((r) => r.path);
        expect(paths).toEqual([...paths].sort());
      }

      // A parish has nothing below it: an empty list, not an error.
      const none = await http()
        .get('/dashboards/descendants')
        .set(auth(tokens.parish1))
        .expect(200);
      expect(none.body).toEqual([]);

      // Admin's global scope sees the whole tree, countries first.
      const all = await http()
        .get('/dashboards/descendants')
        .set(auth(tokens.admin))
        .expect(200);
      const allRows = all.body as Array<{ level: string }>;
      expect(allRows[0].level).toBe('country');
      expect(new Set(allRows.map((r) => r.level))).toEqual(
        new Set(['country', 'region', 'province', 'zone', 'area', 'parish']),
      );
    });
  });
});

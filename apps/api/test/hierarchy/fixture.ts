/**
 * Deterministic hierarchy fixture built directly with SQL (not the seeder), so
 * the tests know every number by construction.
 *
 * Shape:
 *   Country A (NG)                Country B (GH)
 *     Region A1, Region A2          Region B1
 *       Province A1P1                 Province B1P1
 *         Zone A1P1Z1                   Zone B1P1Z1
 *           Area A1P1Z1A1                 Area B1P1Z1A1
 *             Parish A1P1Z1A1PA1 (own: 3 converts, 2 members)
 *             Parish A1P1Z1A1PA2 (sibling: 5 converts, 4 members)
 *
 * Converts/members are owned ONLY by parishes except where a test explicitly
 * adds an "own-level" row (area/zone/...), which is how the spec says
 * registration works: every level can add to its own unit.
 */
import { Client } from 'pg';
import { TestUnit, TestUser } from './helpers';

export const ADMIN_PASSWORD = 'GoYeAdminPass2026';

export async function buildFixture(db: Client): Promise<{
  units: Record<string, Record<string, TestUnit>>;
  users: Record<string, TestUser>;
  admin: TestUser;
}> {
  // Clean slate for the fixture tables (CASCADE order matters).
  await db.query(`
    TRUNCATE unit_stats, sync_events, audit_logs, tract_shares, tracts, stage_history,
             followup_logs, followup_tasks, members, converts, refresh_tokens, otp_codes,
             device_tokens, message_usage, consent_events, erasure_requests,
             users, org_units RESTART IDENTITY CASCADE
  `);
  await db.query("SELECT set_config('app.defer_stats', 'on', false)");

  const units: Record<string, Record<string, TestUnit>> = {
    country: {},
    region: {},
    province: {},
    zone: {},
    area: {},
    parish: {},
  };

  async function addUnit(
    key: string,
    level: string,
    name: string,
    parentId: string | null,
  ): Promise<TestUnit> {
    const res = await db.query<TestUnit>(
      `INSERT INTO org_units (parent_id, level, name) VALUES ($1,$2,$3)
       RETURNING id, name, level::text AS level, path::text AS path, parent_id`,
      [parentId, level, name],
    );
    units[level][key] = res.rows[0];
    return res.rows[0];
  }

  // ---------------------------------------------------------------- country A
  const cA = await addUnit('A', 'country', 'Country A', null);
  const rA1 = await addUnit('A1', 'region', 'Region A1', cA.id);
  const pA1 = await addUnit('A1P1', 'province', 'Province A1P1', rA1.id);
  const zA1 = await addUnit('A1P1Z1', 'zone', 'Zone A1P1Z1', pA1.id);
  const aA1 = await addUnit('A1P1Z1A1', 'area', 'Area A1P1Z1A1', zA1.id);
  const pa1 = await addUnit('A1P1Z1A1PA1', 'parish', 'Parish ONE', aA1.id);
  const pa2 = await addUnit(
    'A1P1Z1A1PA2',
    'parish',
    'Parish TWO (sibling)',
    aA1.id,
  );
  await addUnit('A2', 'region', 'Region A2', cA.id);

  // ---------------------------------------------------------------- country B
  const cB = await addUnit('B', 'country', 'Country B', null);
  const rB1 = await addUnit('B1', 'region', 'Region B1', cB.id);
  const pB1 = await addUnit('B1P1', 'province', 'Province B1P1', rB1.id);
  const zB1 = await addUnit('B1P1Z1', 'zone', 'Zone B1P1Z1', pB1.id);
  const aB1 = await addUnit('B1P1Z1A1', 'area', 'Area B1P1Z1A1', zB1.id);
  await addUnit('B1P1Z1A1PA1', 'parish', 'Parish B ONE', aB1.id);

  // ---------------------------------------------------------------- users
  const hash = await (await import('bcryptjs')).hash(ADMIN_PASSWORD, 8);

  async function addUser(
    who: string,
    role: string,
    unitId: string | null,
    opts: {
      email?: string;
      phone?: string;
      passwordHash?: string;
      id?: string;
    } = {},
  ): Promise<TestUser> {
    const res = await db.query<TestUser>(
      `INSERT INTO users (id, name, phone, email, role, org_unit_id, password_hash)
       VALUES (COALESCE($7::uuid, gen_random_uuid()),$1,$2,$3,$4,$5,$6)
       RETURNING id, role::text AS role, email, phone, org_unit_id`,
      [
        `${who} user`,
        opts.phone ?? null,
        opts.email ?? null,
        role,
        unitId,
        opts.passwordHash ?? null,
        opts.id ?? null,
      ],
    );
    return res.rows[0];
  }

  const admin = await addUser('admin', 'ADMIN', null, {
    email: 'admin@goye.test',
    passwordHash: hash,
    id: process.env.TEST_ADMIN_ID,
  });

  // Every seeded leader also LEADS their unit (org_units.leader_user_id), which
  // is what lets them create the level beneath them in 3.1. Set after the users
  // exist so the FK is satisfied.
  const users: Record<string, TestUser> = {
    admin,
    countryA: await addUser('countryA', 'COUNTRY_LEADER', cA.id, {
      phone: '+2340000000001',
    }),
    countryB: await addUser('countryB', 'COUNTRY_LEADER', cB.id, {
      phone: '+2340000000002',
    }),
    regionA1: await addUser('regionA1', 'REGION_LEADER', rA1.id, {
      phone: '+2340000000003',
    }),
    provinceA1: await addUser('provinceA1', 'PROVINCE_LEADER', pA1.id, {
      phone: '+2340000000004',
    }),
    zoneA1: await addUser('zoneA1', 'ZONE_LEADER', zA1.id, {
      phone: '+2340000000005',
    }),
    areaA1: await addUser('areaA1', 'AREA_LEADER', aA1.id, {
      phone: '+2340000000006',
    }),
    parish1: await addUser('parish1', 'PARISH_PASTOR_ADMIN', pa1.id, {
      phone: '+2340000000007',
    }),
    parish2: await addUser('parish2', 'PARISH_PASTOR_ADMIN', pa2.id, {
      phone: '+2340000000008',
    }),
    soulWinner1: await addUser('soulWinner1', 'SOUL_WINNER', pa1.id, {
      phone: '+2340000000009',
    }),
    followup1: await addUser('followup1', 'FOLLOWUP_WORKER', pa1.id, {
      phone: '+2340000000010',
    }),
  };

  // ---------------------------------------------------------------- data
  async function addConverts(unitId: string, n: number, prefix: string) {
    for (let i = 0; i < n; i++) {
      await db.query(
        `INSERT INTO converts (full_name, phone, consent_given, consent_timestamp,
                               owner_org_unit_id, stage, status)
         VALUES ($1,$2,true,now(),$3,$4,'active')`,
        [
          `${prefix} Convert ${i + 1}`,
          `+2349${String(unitId.replace(/\D/g, '').slice(0, 6)).padStart(6, '0')}${i}`,
          unitId,
          i % 2 === 0 ? 'New Convert' : 'Baptised',
        ],
      );
    }
  }

  async function addMembers(unitId: string, n: number, prefix: string) {
    for (let i = 0; i < n; i++) {
      await db.query(
        `INSERT INTO members (full_name, phone, org_unit_id, is_active)
         VALUES ($1,$2,$3,true)`,
        [
          `${prefix} Member ${i + 1}`,
          `+2348${Date.now()}${i}`.slice(0, 15),
          unitId,
        ],
      );
    }
  }

  await addConverts(pa1.id, 3, 'PA1');
  await addConverts(pa2.id, 5, 'PA2');
  await addMembers(pa1.id, 2, 'PA1');
  await addMembers(pa2.id, 4, 'PA2');

  // own-level registrations: one convert + one member at each rung above parish
  for (const [key, unit] of Object.entries({
    areaA1: aA1,
    zoneA1: zA1,
    provinceA1: pA1,
    regionA1: rA1,
    countryA: cA,
  })) {
    await addConverts(unit.id, 1, key);
    await addMembers(unit.id, 1, key);
  }

  // Every seeded leader also LEADS their unit (org_units.leader_user_id). That
  // is what lets them create the level beneath them in 3.1; set after the users
  // exist so the foreign key holds.
  const leadership: Array<[TestUnit, TestUser]> = [
    [cA, users.countryA],
    [rA1, users.regionA1],
    [pA1, users.provinceA1],
    [zA1, users.zoneA1],
    [aA1, users.areaA1],
    [pa1, users.parish1],
  ];
  for (const [unit, leader] of leadership) {
    await db.query('UPDATE org_units SET leader_user_id = $2 WHERE id = $1', [
      unit.id,
      leader.id,
    ]);
  }

  await db.query("SELECT set_config('app.defer_stats', 'off', false)");
  await db.query('SELECT refresh_all_unit_stats()');

  return { units, users, admin };
}

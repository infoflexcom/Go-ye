/**
 * Seed Go-Ye with a realistic church hierarchy.
 *
 * Default shape (matches the Phase 2 brief):
 *   Admin (no unit)
 *   2 countries
 *     each: 2 regions > 2 provinces > 2 zones > 2 areas > 2 parishes
 *   Every unit at EVERY level owns >= 2 converts and >= 2 members.
 *   One test user per level (plus soul-winner and follow-up worker per parish).
 *
 * `--bulk N` additionally generates N fake converts and N members spread across
 * parishes (default when --bulk is passed without a number: 10,000).
 *
 * Usage:
 *   DATABASE_URL=... npx tsx src/db/scripts/seed.ts [--reset] [--bulk[=N]]
 */
import { Client } from 'pg';
import * as bcrypt from 'bcryptjs';
import { migrate, resetDatabase } from '../migrate';

const args = process.argv.slice(2);
const RESET = args.includes('--reset');
const bulkArg = args.find((a) => a.startsWith('--bulk'));
const BULK = bulkArg ? Number(bulkArg.split('=')[1] ?? 10_000) : 0;

const LEVELS = [
  'country',
  'region',
  'province',
  'zone',
  'area',
  'parish',
] as const;
type Level = (typeof LEVELS)[number];

const FIRST_NAMES = [
  'Chinedu',
  'Grace',
  'Emeka',
  'Blessing',
  'Tunde',
  'Ada',
  'Segun',
  'Chioma',
  'Ibrahim',
  'Folake',
  'Musa',
  'Ngozi',
  'Femi',
  'Esther',
  'Yusuf',
  'Mercy',
  'Kelechi',
  'Ruth',
  'Bola',
  'Daniel',
  'Amina',
  'Peter',
  'Joy',
  'Samuel',
];
const LAST_NAMES = [
  'Okafor',
  'Adeyemi',
  'Nwosu',
  'Balogun',
  'Eze',
  'Okonkwo',
  'Adebayo',
  'Ibrahim',
  'Chukwu',
  'Ojo',
  'Bello',
  'Uche',
  'Adeleke',
  'Olawale',
  'Yakubu',
  'Nnaji',
];
const STAGES = [
  'New Convert',
  "Believers' Class",
  'Baptismal Class',
  'Baptised',
  'Planted in Parish',
];

const rand = (n: number) => Math.floor(Math.random() * n);
const pick = <T>(arr: readonly T[]): T => arr[rand(arr.length)];
const name = () => `${pick(FIRST_NAMES)} ${pick(LAST_NAMES)}`;
const phone = (i: number) => `+2348${String(10_000_000 + i).padStart(8, '0')}`;

export interface SeedOptions {
  reset?: boolean;
  bulk?: number;
  /** Leave the database connection open; the caller closes it. Used by tests. */
  external?: boolean;
}

export async function seedHierarchy(options: SeedOptions = {}) {
  // Seeding is DDL + fixture writing, so it runs as the owner role (same reason
  // as migrate.ts): the API role has no CREATE on `public` by design.
  const url =
    process.env.DATABASE_ADMIN_URL ??
    process.env.DATABASE_URL ??
    'postgresql://goye:goye@localhost:5432/goye';
  const client = new Client({ connectionString: url });
  await client.connect();
  const started = Date.now();

  const reset = options.reset ?? RESET;
  if (reset) await resetDatabase(client);
  const applied = await migrate(client);
  console.log(
    `migrations applied: ${applied.join(', ') || 'none (already up to date)'}`,
  );

  await client.query('BEGIN');
  try {
    // Bulk load: skip per-row roll-up refreshes, do one full pass before COMMIT
    // (see migration 005 — this is what makes 10k+ rows take seconds).
    await client.query("SELECT set_config('app.defer_stats', 'on', true)");
    console.log('truncating seed data…');
    await client.query(`
      TRUNCATE unit_stats, sync_events, audit_logs, tract_shares, tracts, stage_history,
               followup_logs, followup_tasks, members, converts, refresh_tokens, otp_codes,
               users, org_units RESTART IDENTITY CASCADE
    `);

    // ---------------------------------------------------------------- units
    const units: Record<
      string,
      { id: string; name: string; path: string; level: Level }[]
    > = {};
    for (const level of LEVELS) units[level] = [];

    const insertUnit = async (
      level: Level,
      unitName: string,
      code: string,
      parentId: string | null,
      leaderName: string,
      leaderPhone: string,
    ) => {
      const res = await client.query(
        `INSERT INTO org_units (parent_id, level, name, code, leader_name, leader_phone)
         VALUES ($1,$2,$3,$4,$5,$6) RETURNING id, path::text AS path`,
        [parentId, level, unitName, code, leaderName, leaderPhone],
      );
      const row = {
        id: res.rows[0].id,
        name: unitName,
        path: res.rows[0].path,
        level,
      };
      units[level].push(row);
      return row;
    };

    const COUNTRIES = [
      {
        name: 'Nigeria',
        code: 'NG',
        regions: ['Lagos Region', 'Abuja Region'],
      },
      { name: 'Ghana', code: 'GH', regions: ['Accra Region', 'Kumasi Region'] },
    ];

    console.log('building hierarchy…');
    let phoneSeq = 0;
    for (const country of COUNTRIES) {
      const c = await insertUnit(
        'country',
        country.name,
        country.code,
        null,
        name(),
        phone(phoneSeq++),
      );
      for (const regionName of country.regions) {
        const r = await insertUnit(
          'region',
          `${regionName}`,
          `${country.code}-${regionName.slice(0, 2).toUpperCase()}`,
          c.id,
          name(),
          phone(phoneSeq++),
        );
        for (let p = 1; p <= 2; p++) {
          const pv = await insertUnit(
            'province',
            `${country.name} Province ${p}`,
            `${country.code}-P${p}`,
            r.id,
            name(),
            phone(phoneSeq++),
          );
          for (let z = 1; z <= 2; z++) {
            const zn = await insertUnit(
              'zone',
              `Zone ${z} ${country.code}`,
              `${country.code}-P${p}-Z${z}`,
              pv.id,
              name(),
              phone(phoneSeq++),
            );
            for (let a = 1; a <= 2; a++) {
              const ar = await insertUnit(
                'area',
                `Area ${a} Zone ${z}`,
                `${country.code}-P${p}-Z${z}-A${a}`,
                zn.id,
                name(),
                phone(phoneSeq++),
              );
              for (let pa = 1; pa <= 2; pa++) {
                await insertUnit(
                  'parish',
                  `Parish ${pa} Area ${a}`,
                  `${country.code}-P${p}-Z${z}-A${a}-PA${pa}`,
                  ar.id,
                  name(),
                  phone(phoneSeq++),
                );
              }
            }
          }
        }
      }
    }

    const counts = Object.fromEntries(LEVELS.map((l) => [l, units[l].length]));
    console.log('units:', counts);

    // ---------------------------------------------------------------- users
    console.log('creating users (one per level)…');
    const adminPassword =
      process.env.SEED_ADMIN_PASSWORD ?? 'GoYeAdminPass2026';
    const adminHash = await bcrypt.hash(adminPassword, 10);

    const insertUser = async (
      userEmail: string | null,
      userPhone: string | null,
      role: string,
      orgUnitId: string | null,
      userName: string,
      passwordHash: string | null = null,
    ) => {
      const res = await client.query(
        `INSERT INTO users (name, phone, email, role, org_unit_id, password_hash)
         VALUES ($1,$2,$3,$4,$5,$6) RETURNING id`,
        [userName, userPhone, userEmail, role, orgUnitId, passwordHash],
      );
      return res.rows[0].id as string;
    };

    const testUsers: Array<{
      role: string;
      email: string | null;
      phone: string | null;
      unit: string | null;
      password?: string;
    }> = [];

    await insertUser(
      'admin@goye.test',
      null,
      'ADMIN',
      null,
      'HQ Administrator',
      adminHash,
    );
    testUsers.push({
      role: 'ADMIN',
      email: 'admin@goye.test',
      phone: null,
      unit: null,
      password: adminPassword,
    });

    const leaders: Array<[Level, string]> = [
      ['country', 'COUNTRY_LEADER'],
      ['region', 'REGION_LEADER'],
      ['province', 'PROVINCE_LEADER'],
      ['zone', 'ZONE_LEADER'],
      ['area', 'AREA_LEADER'],
      ['parish', 'PARISH_PASTOR_ADMIN'],
    ];

    // First unit of each level gets an easy-to-use test account.
    for (const [level, role] of leaders) {
      const unit = units[level][0];
      const email = `${level}.leader@goye.test`;
      const userPhone = phone(9000 + LEVELS.indexOf(level));
      await insertUser(
        email,
        userPhone,
        role,
        unit.id,
        `${level} leader`,
        null,
      );
      testUsers.push({
        role,
        email,
        phone: userPhone,
        unit: `${unit.name} (${level})`,
      });
    }

    // Every other unit gets a leader too (so the tree is fully staffed).
    for (const [level, role] of leaders) {
      for (const unit of units[level].slice(1)) {
        await insertUser(
          null,
          phone(phoneSeq++),
          role,
          unit.id,
          `${unit.name} leader`,
          null,
        );
      }
    }

    // Soul-winners and follow-up workers in each parish.
    for (const parish of units.parish) {
      await insertUser(
        null,
        phone(phoneSeq++),
        'SOUL_WINNER',
        parish.id,
        `${parish.name} soul-winner`,
        null,
      );
      await insertUser(
        null,
        phone(phoneSeq++),
        'FOLLOWUP_WORKER',
        parish.id,
        `${parish.name} follow-up`,
        null,
      );
    }

    // ---------------------------------------------------------------- converts + members
    console.log('creating converts and members for every unit…');
    let seq = 0;
    const insertConvert = async (
      unitId: string,
      stage: string,
      assignedParishId: string | null,
    ) => {
      await client.query(
        `INSERT INTO converts
           (full_name, phone, gender, age_range, address, decision_date, language,
            consent_given, consent_timestamp, owner_org_unit_id, assigned_parish_id,
            stage, client_uuid)
         VALUES ($1,$2,$3,$4,$5, CURRENT_DATE - ($6 || ' days')::interval, $7,
                 true, now(), $8, $9, $10, gen_random_uuid())`,
        [
          name(),
          phone(seq++),
          pick(['male', 'female']),
          pick(['18-24', '25-34', '35-44', '45-54']),
          'Lagos, Nigeria',
          String(rand(120)),
          pick(['EN', 'Yoruba', 'Hausa', 'Igbo', 'Pidgin']),
          unitId,
          assignedParishId,
          stage,
        ],
      );
    };
    const insertMember = async (unitId: string) => {
      await client.query(
        `INSERT INTO members
           (full_name, phone, email, gender, date_of_birth, address, marital_status,
            department, date_joined, org_unit_id, client_uuid)
         VALUES ($1,$2,$3,$4, CURRENT_DATE - ($5 || ' years')::interval, $6, $7, $8,
                 CURRENT_DATE - ($9 || ' days')::interval, $10, gen_random_uuid())`,
        [
          name(),
          phone(seq++),
          `member${seq}@goye.test`,
          pick(['male', 'female']),
          String(20 + rand(40)),
          'Lagos, Nigeria',
          pick(['single', 'married']),
          pick(['Choir', 'Ushering', 'Evangelism', 'Media', 'Children']),
          String(rand(3000)),
          unitId,
        ],
      );
    };

    for (const level of LEVELS) {
      for (const unit of units[level]) {
        // >= 2 directly-registered converts and 2 members at EVERY level
        const parish = level === 'parish' ? unit.id : pick(units.parish).id;
        for (let i = 0; i < 2; i++) {
          await insertConvert(unit.id, pick(STAGES), parish);
        }
        for (let i = 0; i < 2; i++) await insertMember(unit.id);
      }
    }

    if (BULK > 0) {
      console.log(`generating ${BULK} bulk converts and ${BULK} bulk members…`);
      const parishIds = units.parish.map((p) => p.id);
      // Chunked multi-row inserts keep this fast enough for 10k+ rows.
      const CHUNK = 500;
      for (let i = 0; i < BULK; i += CHUNK) {
        const values: string[] = [];
        const params: unknown[] = [];
        for (let j = 0; j < CHUNK && i + j < BULK; j++) {
          const base = params.length;
          values.push(
            `($${base + 1},$${base + 2},$${base + 3},$${base + 4},'Lagos, Nigeria',CURRENT_DATE - ($${base + 5}::int || ' days')::interval,'EN',true,now(),$${base + 6}::uuid,$${base + 7}::uuid,$${base + 8}::convert_stage,gen_random_uuid())`,
          );
          params.push(
            name(),
            phone(seq++),
            pick(['male', 'female']),
            pick(['18-24', '25-34', '35-44']),
            String(rand(365)),
            pick(parishIds),
            pick(parishIds),
            pick(STAGES),
          );
        }
        await client.query(
          `INSERT INTO converts (full_name, phone, gender, age_range, address, decision_date,
             language, consent_given, consent_timestamp, owner_org_unit_id, assigned_parish_id,
             stage, client_uuid) VALUES ${values.join(',')}`,
          params,
        );
      }
      for (let i = 0; i < BULK; i += CHUNK) {
        const values: string[] = [];
        const params: unknown[] = [];
        for (let j = 0; j < CHUNK && i + j < BULK; j++) {
          const base = params.length;
          values.push(
            `($${base + 1},$${base + 2},$${base + 3},CURRENT_DATE - ($${base + 4}::int || ' years')::interval,'Lagos, Nigeria','single',$${base + 5},CURRENT_DATE,$${base + 6}::uuid,gen_random_uuid())`,
          );
          params.push(
            name(),
            phone(seq++),
            `bulk${seq}@goye.test`,
            String(18 + rand(45)),
            pick(['Choir', 'Ushering', 'Media']),
            pick(parishIds),
          );
        }
        await client.query(
          `INSERT INTO members (full_name, phone, email, date_of_birth, address, marital_status,
             department, date_joined, org_unit_id, client_uuid) VALUES ${values.join(',')}`,
          params,
        );
      }
    }

    // ---------------------------------------------------------------- tracts
    console.log('creating tracts…');
    for (const language of [
      'EN',
      'Yoruba',
      'Hausa',
      'Igbo',
      'French',
      'Pidgin',
    ]) {
      await client.query(
        `INSERT INTO tracts (title, language, media_type, body)
         VALUES ($1,$2,'text',$3)`,
        [
          `Who is Jesus? (${language})`,
          language,
          'God loves you and has a plan for your life. This tract explains the Gospel in your language.',
        ],
      );
    }

    console.log('refreshing roll-ups once…');
    await client.query('SELECT refresh_all_unit_stats()');

    await client.query('COMMIT');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  }

  const summary = await client.query(`
    SELECT
      (SELECT count(*) FROM org_units)::int AS units,
      (SELECT count(*) FROM users)::int AS users,
      (SELECT count(*) FROM converts)::int AS converts,
      (SELECT count(*) FROM members)::int AS members,
      (SELECT count(*) FROM unit_stats)::int AS stat_rows
  `);
  console.log('seeded:', summary.rows[0]);

  const adminTotals = await client.query(`
    SELECT level, count(*)::int AS units,
           sum(direct_converts)::int AS direct_converts,
           sum(total_converts)::int AS total_converts
      FROM org_units o JOIN unit_stats s ON s.unit_id = o.id
     GROUP BY level ORDER BY min(org_level_rank(o.level))
  `);
  console.log('per-level roll-ups:');
  for (const r of adminTotals.rows) console.log('  ', r);

  console.log('\nTest accounts (password for admin only):');
  console.log(
    '  ADMIN              admin@goye.test /',
    process.env.SEED_ADMIN_PASSWORD ?? 'GoYeAdminPass2026',
  );
  console.log(
    '  leaders            <level>.leader@goye.test  (OTP: use the mock SMS log)',
  );
  console.log(`\nDone in ${((Date.now() - started) / 1000).toFixed(1)}s`);
  await client.end();
}

async function main() {
  await seedHierarchy({ reset: RESET, bulk: BULK });
}

// Importable as well as runnable: `demo-tenant.ts` builds on this seeder, and a
// module that runs `main()` on import cannot be reused. Guarded the same way as
// `migrate.ts`.
if (require.main === module) {
  main().catch((err) => {
    console.error('SEED FAILED:', err.message);
    process.exit(1);
  });
}

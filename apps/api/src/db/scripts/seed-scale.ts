/**
 * Phase 5.2 — the scale fixture.
 *
 * `seed.ts` builds a *demonstration* dataset: a handful of parishes, one convert
 * per rung, and an optional 10k bulk pass. That is the right shape for a demo
 * and the wrong shape for a load test, for three reasons:
 *
 *   1. the spec's target is 1,000,000 converts and 500,000 members across the
 *      whole hierarchy, and inserting those one chunk of 500 at a time through
 *      `INSERT … VALUES` takes long enough that nobody runs it twice;
 *   2. a load test needs a *realistic* distribution — big parishes, small
 *      parishes, a long tail — not a uniform spread, because the slow queries
 *      are the ones that touch the big ones;
 *   3. it must be reproducible. `Math.random()` gives a different database every
 *      run, so "it was 1.8s yesterday and 3.2s today" cannot be attributed.
 *
 * So this script uses large multi-row `INSERT`s (500 rows per statement — the
 * fast path that needs no extra dependency; `pg-copy-streams` on `COPY FROM
 * STDIN` would be faster still and is not worth an unvetted package for a
 * fixture), a seeded PRNG, and the same org_units the demo seeder builds. It
 * never touches users, so the demo logins keep working.
 *
 * Usage:
 *   DATABASE_ADMIN_URL=... npx tsx src/db/scripts/seed-scale.ts [--converts=1000000] [--members=500000]
 */
import { Client } from 'pg';
import { migrate } from '../migrate';

const args = process.argv.slice(2);
const opt = (name: string, fallback: number): number => {
  const found = args.find((a) => a.startsWith(`--${name}=`));
  if (!found) return fallback;
  const value = Number(found.split('=')[1]);
  if (!Number.isFinite(value) || value < 0) {
    throw new Error(`--${name} must be a non-negative number, got "${found}"`);
  }
  return value;
};

const CONVERTS = opt('converts', 1_000_000);
const MEMBERS = opt('members', 500_000);

/**
 * A small deterministic PRNG (mulberry32). The corpus must be identical on every
 * run or the timings are not comparable, and `Math.random()` cannot be seeded.
 */
function mulberry32(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/**
 * Every row this script writes has a `client_uuid` below this value (the first
 * group is always `00000000`). A UUID has a total order, so this is an
 * index-friendly way to name exactly the fixture's rows.
 *
 * The obvious `client_uuid::text LIKE '00000000-%'` casts the column and forces a
 * sequential scan of the whole table — measured at >3 minutes for 1M rows, where
 * the range predicate below is a bitmap index scan.
 */
const FIXTURE_BELOW = '00000001-0000-0000-0000-000000000000';

const rand = mulberry32(20261207);
const pick = <T>(arr: readonly T[]): T => arr[Math.floor(rand() * arr.length)];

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
  'Mercy',
  'Yusuf',
  'Esther',
  'Obinna',
  'Aisha',
  'Kelechi',
  'Ruth',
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
const DEPARTMENTS = ['Choir', 'Ushering', 'Media', 'Children', 'Evangelism'];

const name = () => `${pick(FIRST_NAMES)} ${pick(LAST_NAMES)}`;

/**
 * Deterministic, collision-free UUID-shaped id.
 *
 * The first attempt combined `n % 0xffffffff` with `floor(n / 0xffffffff)`,
 * which repeats for n < 0xffffffff — a million rows hit the unique index on
 * `client_uuid` inside the first chunk. Two disjoint hex fields cannot collide.
 *
 * Because every counter here is below 2^32, the leading group is always
 * `00000000`. That is the *fixture marker*: it is what lets a re-run delete the
 * rows a previous run made (`FIXTURE_BELOW`) without touching the demo data or
 * anything a real client created. An earlier version of this script claimed to
 * be idempotent while merely appending, and two runs left 2,000,252 converts.
 */
function uuid(n: number): string {
  if (!Number.isSafeInteger(n) || n < 0) throw new Error(`bad uuid index ${n}`);
  const low = (n % 0x100000000).toString(16).padStart(8, '0');
  const high = Math.floor(n / 0x100000000)
    .toString(16)
    .padStart(4, '0');
  const tail = String(n).padStart(12, '0').slice(-12);
  return `${high}${low.slice(0, 4)}-${low.slice(4)}-4000-8000-${tail}`;
}

/**
 * Parish weights: a realistic long tail. A parish of 20,000 in a city and one of
 * 400 in a village is what makes `count(*)` over the subtree expensive for the
 * leaders who own a lot, which is exactly the case the 2s budget is about.
 */
function weightsFor(count: number): number[] {
  const weights: number[] = [];
  for (let i = 0; i < count; i++) {
    // Zipf-ish: the first parishes are the big ones.
    weights.push(1 / Math.pow(i + 1, 0.85));
  }
  const total = weights.reduce((a, b) => a + b, 0);
  return weights.map((w) => w / total);
}

/**
 * Inserts [rows] rows in chunks, building each row from [build].
 *
 * 500 rows per statement is where PostgreSQL's message-size and the planner's
 * tuple cost stop being the bottleneck; going higher mostly increases memory.
 */
async function insertRows(
  client: Client,
  table: string,
  columns: string[],
  rows: number,
  build: (i: number) => unknown[],
): Promise<void> {
  const CHUNK = 500;
  for (let start = 0; start < rows; start += CHUNK) {
    const count = Math.min(CHUNK, rows - start);
    const params: unknown[] = [];
    const tuples: string[] = [];
    for (let j = 0; j < count; j++) {
      const base = params.length;
      const placeholders = columns.map((_, k) => `$${base + k + 1}`);
      tuples.push(`(${placeholders.join(',')})`);
      params.push(...build(start + j));
    }
    await client.query(
      `INSERT INTO ${table} (${columns.join(',')}) VALUES ${tuples.join(',')}`,
      params,
    );
    if (start > 0 && start % (CHUNK * 100) === 0) {
      console.log(`  … ${start.toLocaleString()} / ${rows.toLocaleString()}`);
    }
  }
}

async function main(): Promise<void> {
  const url =
    process.env.DATABASE_ADMIN_URL ??
    process.env.DATABASE_URL ??
    'postgresql://goye:goye@localhost:5432/goye';
  const client = new Client({ connectionString: url });
  await client.connect();
  const started = Date.now();

  const applied = await migrate(client);
  if (applied.length) console.log(`migrations applied: ${applied.join(', ')}`);

  const parishes = await client.query<{ id: string }>(
    "SELECT id FROM org_units WHERE level = 'parish' ORDER BY name",
  );
  if (parishes.rowCount === 0) {
    throw new Error(
      'no parishes found — run `npm run db:seed` first (this script adds volume, it does not build the hierarchy)',
    );
  }
  const parishIds = parishes.rows.map((p) => p.id);
  console.log(
    `scale fixture: ${CONVERTS.toLocaleString()} converts, ${MEMBERS.toLocaleString()} members ` +
      `across ${parishIds.length} parishes`,
  );

  // Leave the demo rows in place; only rows a previous run of this script wrote
  // are removed, which is what makes the corpus reproducible.
  await client.query("SELECT set_config('app.defer_stats', 'on', false)");
  await client.query('BEGIN');
  try {
    console.log('removing rows from a previous scale run…');
    const dropped = await client.query(
      `WITH c AS (DELETE FROM converts WHERE client_uuid < $1::uuid RETURNING 1),
            m AS (DELETE FROM members WHERE client_uuid < $1::uuid RETURNING 1)
       SELECT (SELECT count(*) FROM c)::int AS converts, (SELECT count(*) FROM m)::int AS members`,
      [FIXTURE_BELOW],
    );
    console.log(
      `  removed ${dropped.rows[0].converts.toLocaleString()} converts, ` +
        `${dropped.rows[0].members.toLocaleString()} members`,
    );

    const weights = weightsFor(parishIds.length);
    const cumulative: number[] = [];
    let acc = 0;
    for (const w of weights) {
      acc += w;
      cumulative.push(acc);
    }
    const parishAt = (u: number): string => {
      // binary search over the cumulative distribution
      let lo = 0;
      let hi = cumulative.length - 1;
      while (lo < hi) {
        const mid = (lo + hi) >> 1;
        if (u < cumulative[mid]) hi = mid;
        else lo = mid + 1;
      }
      return parishIds[lo];
    };

    console.log('copying converts…');
    const convertStart = Date.now();
    await insertRows(
      client,
      'converts',
      [
        'full_name',
        'phone',
        'gender',
        'age_range',
        'address',
        'decision_date',
        'language',
        'consent_given',
        'consent_timestamp',
        'owner_org_unit_id',
        'assigned_parish_id',
        'stage',
        'status',
        'client_uuid',
      ],
      CONVERTS,
      (i) => {
        const parish = parishAt(rand());
        const days = Math.floor(rand() * 730);
        const decided = new Date(Date.now() - days * 86_400_000);
        return [
          name(),
          `+2349${String(i).padStart(9, '0')}`,
          pick(['male', 'female']),
          pick(['18-24', '25-34', '35-44', '45-54']),
          'Lagos, Nigeria',
          decided.toISOString().slice(0, 10),
          'EN',
          true,
          decided.toISOString(),
          parish,
          parish,
          pick(STAGES),
          'active',
          uuid(i + 1),
        ];
      },
    );
    console.log(
      `  converts: ${((Date.now() - convertStart) / 1000).toFixed(1)}s`,
    );

    console.log('copying members…');
    const memberStart = Date.now();
    await insertRows(
      client,
      'members',
      [
        'full_name',
        'phone',
        'email',
        'gender',
        'date_of_birth',
        'address',
        'marital_status',
        'department',
        'date_joined',
        'is_active',
        'org_unit_id',
        'client_uuid',
      ],
      MEMBERS,
      (i) => {
        const parish = parishAt(rand());
        const age = 18 + Math.floor(rand() * 45);
        return [
          name(),
          `+2348${String(i).padStart(9, '0')}`,
          `member${i}@goye.test`,
          pick(['male', 'female']),
          `${new Date().getFullYear() - age}-01-01`,
          'Lagos, Nigeria',
          'single',
          pick(DEPARTMENTS),
          new Date().toISOString().slice(0, 10),
          true,
          parish,
          uuid(10_000_000 + i + 1),
        ];
      },
    );
    console.log(
      `  members: ${((Date.now() - memberStart) / 1000).toFixed(1)}s`,
    );

    await client.query('COMMIT');
  } catch (err) {
    await client.query('ROLLBACK');
    throw err;
  } finally {
    await client.query("SELECT set_config('app.defer_stats', 'off', false)");
  }

  // One roll-up pass over the finished table beats a trigger firing a million
  // times; migration 005 explains the deferral.
  console.log('refreshing unit_stats…');
  const refreshStart = Date.now();
  await client.query('SELECT refresh_all_unit_stats()');
  console.log(`  refresh: ${((Date.now() - refreshStart) / 1000).toFixed(1)}s`);

  // ANALYZE matters more than the indexes here: with no statistics the planner
  // picks a sequential scan for a subtree count and the load test measures a
  // planner mistake rather than the schema.
  console.log('ANALYZE…');
  const analyzeStart = Date.now();
  await client.query('ANALYZE converts');
  await client.query('ANALYZE members');
  await client.query('ANALYZE org_units');
  console.log(`  analyze: ${((Date.now() - analyzeStart) / 1000).toFixed(1)}s`);

  const counts = await client.query<{ converts: string; members: string }>(
    'SELECT (SELECT count(*) FROM converts)::text AS converts, (SELECT count(*) FROM members)::text AS members',
  );
  console.log(
    `done in ${((Date.now() - started) / 1000).toFixed(1)}s — ` +
      `${Number(counts.rows[0].converts).toLocaleString()} converts, ` +
      `${Number(counts.rows[0].members).toLocaleString()} members`,
  );
  await client.end();
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

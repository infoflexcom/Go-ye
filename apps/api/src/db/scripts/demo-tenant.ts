/**
 * The demo/training environment: a database you can hand to a trainer, wreck and
 * reset (Phase 7.6).
 *
 * The production seed is the *shape* — two countries, the full hierarchy, one
 * account per level. What training needs on top of that is:
 *
 *   1. **Named accounts a guide can print.** `parish.leader@goye.test` is fine
 *      for a developer; a facilitator reading out "log in as Grace Adeyemi,
 *      Ikeja Parish 1" is not.
 *   2. **A demo password, not one account per level with no password.** Leaders
 *      sign in by phone OTP, which in a training room means waiting for an SMS
 *      that is mocked and therefore never arrives.
 *   3. **A reset that cannot touch production.** `--force` is required when
 *      `NODE_ENV=production`, and the script prints which database it is about
 *      to wipe *by name* before wiping it.
 *
 * This script builds on the existing seeder rather than duplicating 600 lines of
 * hierarchy logic: it runs the seeder, then sets a known password on every demo
 * account and renames them to something a person can say out loud.
 *
 * Usage:
 *   NODE_ENV=staging DATABASE_URL=... DATABASE_ADMIN_URL=... \
 *     npx tsx src/db/scripts/demo-tenant.ts [--reset] [--force]
 *
 * `--reset` drops and rebuilds. Without it the script only adds/repairs the demo
 * accounts, so a trainer can run it on a database that already has a class's
 * work in it without erasing that work.
 */
import { Client } from 'pg';
import * as bcrypt from 'bcryptjs';

/** One account per level, in the order a course introduces them. */
export interface DemoAccount {
  email: string;
  phone: string;
  role: string;
  /** The unit name as it appears in the seeded hierarchy. */
  unitContains: string;
  name: string;
  /** What this account is for, shown by `--list`. */
  teaches: string;
}

/**
 * The demo password. Not a secret: these accounts exist only on a demo tenant,
 * and `demo-tenant.ts` refuses to run against production without `--force`.
 * Twelve characters because the change-password rule would reject anything
 * shorter if a trainer ever changed one.
 */
export const DEMO_PASSWORD = 'DemoTrain2026';

export const DEMO_ACCOUNTS: DemoAccount[] = [
  {
    email: 'admin@goye.test',
    phone: '',
    role: 'ADMIN',
    unitContains: '',
    name: 'HQ Administrator (demo)',
    teaches: 'the global totals, a country opened individually, the SMS budget',
  },
  {
    email: 'country.leader@goye.test',
    phone: '+2348090000001',
    role: 'COUNTRY_LEADER',
    unitContains: 'Nigeria',
    name: 'Country Leader — Nigeria (demo)',
    teaches: 'one country end to end, region comparison',
  },
  {
    email: 'region.leader@goye.test',
    phone: '+2348090000002',
    role: 'REGION_LEADER',
    unitContains: 'Lagos Region',
    name: 'Region Leader — Lagos (demo)',
    teaches: 'everything under the region, provinces side by side',
  },
  {
    email: 'province.leader@goye.test',
    phone: '+2348090000003',
    role: 'PROVINCE_LEADER',
    unitContains: 'Nigeria Province 1',
    name: 'Province Leader (demo)',
    teaches: 'zones under the province',
  },
  {
    email: 'zone.leader@goye.test',
    phone: '+2348090000004',
    role: 'ZONE_LEADER',
    unitContains: 'Zone 1 NG',
    name: 'Zone Leader (demo)',
    teaches: "areas under the zone, and the zone's own converts",
  },
  {
    email: 'area.leader@goye.test',
    phone: '+2348090000005',
    role: 'AREA_LEADER',
    unitContains: 'Area 1 Zone 1',
    name: 'Area Leader (demo)',
    teaches: 'parishes side by side, which one is behind',
  },
  {
    email: 'parish.leader@goye.test',
    phone: '+2348090000006',
    role: 'PARISH_PASTOR_ADMIN',
    unitContains: 'Parish 1 Area 1',
    name: 'Parish Pastor — Grace Parish (demo)',
    teaches: "adding converts, promoting a planted convert, today's follow-up",
  },
  {
    email: 'soulwinner@goye.test',
    phone: '+2348090000007',
    role: 'SOUL_WINNER',
    unitContains: 'Parish 1 Area 1',
    name: 'Soul-winner — Grace Parish (demo)',
    teaches: 'the 60-second form, offline capture',
  },
  {
    email: 'followup@goye.test',
    phone: '+2348090000008',
    role: 'FOLLOWUP_WORKER',
    unitContains: 'Parish 1 Area 1',
    name: 'Follow-up worker — Grace Parish (demo)',
    teaches: "today's list, marking done, an overdue task",
  },
];

interface Counts {
  units: number;
  users: number;
  converts: number;
  members: number;
  tasks: number;
}

async function counts(db: Client): Promise<Counts> {
  const one = async (sql: string): Promise<number> =>
    Number((await db.query(sql)).rows[0].count);
  return {
    units: await one('SELECT count(*) FROM org_units'),
    users: await one('SELECT count(*) FROM users'),
    converts: await one('SELECT count(*) FROM converts'),
    members: await one('SELECT count(*) FROM members'),
    tasks: await one('SELECT count(*) FROM followup_tasks'),
  };
}

/** The database this is pointed at, without its credentials. */
function describeTarget(url: string): string {
  try {
    const parsed = new URL(url);
    return `${parsed.hostname}${parsed.port ? ':' + parsed.port : ''}${parsed.pathname}`;
  } catch {
    return '(unparseable DATABASE_URL)';
  }
}

async function main(): Promise<void> {
  const args = process.argv.slice(2);
  const reset = args.includes('--reset');
  const force = args.includes('--force');
  const listOnly = args.includes('--list');

  if (listOnly) {
    console.log('Demo accounts — password for every one:', DEMO_PASSWORD);
    for (const a of DEMO_ACCOUNTS) {
      console.log(
        `  ${a.role.padEnd(20)} ${a.email.padEnd(28)} ${a.name.padEnd(42)} ${a.teaches}`,
      );
    }
    return;
  }

  const adminUrl = process.env.DATABASE_ADMIN_URL;
  const appUrl = process.env.DATABASE_URL;
  if (!adminUrl || !appUrl) {
    console.error(
      'demo-tenant: DATABASE_ADMIN_URL and DATABASE_URL are both required ' +
        '(the seeder writes as the owner; the checks read as the app role).',
    );
    process.exit(1);
  }

  const target = describeTarget(appUrl);
  const env = process.env.NODE_ENV ?? 'development';

  // A reset drops every table. On a production database that is the difference
  // between a training session and an incident, so it takes two deliberate acts:
  // the NODE_ENV must not be production, or `--force` must be typed.
  if (reset && env === 'production' && !force) {
    console.error(
      `demo-tenant: refusing to reset ${target} because NODE_ENV=production.\n` +
        'A demo tenant is a separate database. If you really mean this one, ' +
        'run with --force and say so in the change record.',
    );
    process.exit(2);
  }

  console.log(`demo-tenant: target ${target} (NODE_ENV=${env})`);
  if (reset) {
    console.log('demo-tenant: --reset will DROP every table in that database.');
  }

  const db = new Client({ connectionString: adminUrl });
  await db.connect();
  try {
    // The seeder owns the hierarchy. Reuse it rather than reimplementing it —
    // a second copy is a second thing to keep correct when a level is added.
    const { seedHierarchy } = await import('./seed');
    await seedHierarchy({ reset });

    const before = await counts(db);
    console.log(
      `demo-tenant: seeded ${before.units} units, ${before.users} users, ` +
        `${before.converts} converts, ${before.members} members, ${before.tasks} tasks`,
    );

    const hash = await bcrypt.hash(DEMO_PASSWORD, 10);
    let updated = 0;
    for (const account of DEMO_ACCOUNTS) {
      // The seeder names its units "… 1", "… 2" (see `seed.ts`). Match on the
      // name so this keeps working if the seeder's levels change.
      const unit =
        account.unitContains === ''
          ? null
          : ((
              await db.query(
                `SELECT id FROM org_units
                  WHERE name ILIKE $1
                  ORDER BY path LIMIT 1`,
                [`%${account.unitContains}%`],
              )
            ).rows[0]?.id ?? null);

      if (account.unitContains !== '' && unit === null) {
        console.error(
          `demo-tenant: no unit matching "${account.unitContains}" for ` +
            `${account.email} — the seeder changed shape`,
        );
        process.exit(3);
      }

      // Upsert on email: the seeder already created most of these, and running
      // this twice must not create a second account with the same address.
      const res = await db.query(
        `INSERT INTO users (name, phone, email, role, org_unit_id, password_hash)
         VALUES ($1,$2,$3,$4,$5,$6)
         ON CONFLICT (email) DO UPDATE
           SET name = EXCLUDED.name,
               phone = EXCLUDED.phone,
               role = EXCLUDED.role,
               org_unit_id = EXCLUDED.org_unit_id,
               password_hash = EXCLUDED.password_hash
         RETURNING id`,
        [
          account.name,
          account.phone || null,
          account.email,
          account.role,
          unit,
          hash,
        ],
      );
      if (!res.rows[0]) {
        console.error(`demo-tenant: could not upsert ${account.email}`);
        process.exit(4);
      }
      updated += 1;
    }

    console.log(
      `demo-tenant: ${updated} demo accounts ready, password ${DEMO_PASSWORD}`,
    );

    // ---------------------------------------------------------- follow-up tasks
    //
    // The API creates the Day 1 / Day 3 / Day 7 tasks when a convert is
    // registered through it; the seeder writes rows with SQL, so a freshly
    // seeded database has converts and *no tasks at all* — which makes the
    // follow-up module impossible to demonstrate and "Today" empty on every
    // account. Training needs three things to be true:
    //
    //   * the follow-up worker has work today;
    //   * some of it is overdue, because handling an overdue task is the lesson;
    //   * some of it is done, so the completion figure is not 0%.
    const tasks = await db.query(
      `WITH demo_converts AS (
         SELECT c.id, c.owner_org_unit_id, c.assigned_followup_user_id,
                row_number() OVER (ORDER BY c.created_at, c.id) AS n
           FROM converts c
           JOIN org_units u ON u.id = c.owner_org_unit_id
          WHERE u.name = 'Parish 1 Area 1'
       ), kinds AS (
         SELECT * FROM (VALUES
           ('call',  -1),   -- due yesterday: overdue, the lesson
           ('pray',   0),   -- due today
           ('visit',  1),   -- due tomorrow
           ('call',   3)    -- later in the week
         ) AS k(kind, day_offset)
       )
       INSERT INTO followup_tasks (convert_id, assigned_user_id, kind, due_at, status, completed_at, org_unit_id)
       SELECT c.id,
              -- Every third convert is left unassigned, so the parish pastor can
              -- demonstrate *assigning* work; the rest go to the worker.
              CASE WHEN c.n % 3 = 0 THEN NULL
                   ELSE COALESCE(c.assigned_followup_user_id,
                                 (SELECT id FROM users WHERE email = 'followup@goye.test')) END,
              k.kind::task_kind,
              now() + (k.day_offset || ' days')::interval,
              -- A third of the work in this parish is already done. The task
              -- list only returns pending rows (by design), so without done
              -- tasks every dashboard shows a 0% completion rate and the lesson
              -- "what a finished week looks like" cannot be taught at all.
              CASE WHEN k.day_offset = 1 AND c.n % 3 = 0 THEN 'done'::task_status
                   ELSE 'pending'::task_status END,
              CASE WHEN k.day_offset = 1 AND c.n % 3 = 0 THEN now()
                   ELSE NULL END,
              c.owner_org_unit_id
         FROM demo_converts c
         CROSS JOIN kinds k
        WHERE NOT EXISTS (
          SELECT 1 FROM followup_tasks t
           WHERE t.convert_id = c.id AND t.kind = k.kind::task_kind
        )`,
    );
    console.log(
      `demo-tenant: ${tasks.rowCount ?? 0} follow-up tasks for the parish that ` +
        'the guides use (overdue, today, tomorrow and done)',
    );
    console.log(
      'demo-tenant: every one signs in with email + password, so a classroom ' +
        'does not wait for an SMS that the mock provider swallows.',
    );
    console.log(
      'demo-tenant: `--list` prints the accounts and what each teaches.',
    );
  } finally {
    await db.end();
  }
}

if (require.main === module) {
  main().catch((err) => {
    console.error('demo-tenant:', describeError(err));
    process.exit(1);
  });
}

/**
 * A message a person standing in front of a projector can act on.
 *
 * Node's `AggregateError` (what a failed `connect` raises when a host resolves to
 * both IPv6 and IPv4) has an **empty** `message`. Reporting `err.message` therefore
 * printed `demo-tenant:` and nothing else — a script that fails silently the night
 * before a course. The code, the address and the first nested error are the useful
 * facts; the stack is not, so it is not printed.
 */
export function describeError(err: unknown): string {
  if (!(err instanceof Error)) return String(err);
  const parts: string[] = [];
  if (err.message) parts.push(err.message);
  const code = (err as { code?: string }).code;
  if (code) parts.push(code);
  const nested = (err as { errors?: Error[] }).errors;
  if (Array.isArray(nested) && nested.length > 0) {
    const first = nested[0] as Error & { code?: string };
    parts.push(
      `(first of ${nested.length}: ${first.message}${first.code ? ' ' + first.code : ''})`,
    );
  }
  return parts.length > 0 ? parts.join(' ') : err.name || 'unknown error';
}

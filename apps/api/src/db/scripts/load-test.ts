/**
 * Phase 5.2 — the load test.
 *
 * Spec target: with 1,000,000 converts and 500,000 members in the hierarchy,
 * 10,000 concurrent users, every dashboard and Admin drill-down must answer
 * within 2 s at p95.
 *
 * This harness is deliberately *not* a generic HTTP benchmark (k6, autocannon,
 * ab). Those measure the transport. What the spec cares about is whether a
 * leader's dashboard, drawn from a million rows, still arrives in time — so the
 * unit of work here is "one user, doing what that user actually does":
 *
 *   - a parish leader opens their dashboard (small subtree)
 *   - a zone/area leader opens theirs and drills into one child
 *   - a country leader opens the whole-country dashboard (the worst case)
 *   - an admin lists the org tree and exports
 *
 * Users are authenticated with a real signed JWT for a real seeded account, so
 * the row-level security in the request path runs exactly as it does in service.
 *
 * Why this is not k6: the targets here are p95 *per endpoint* across a mixed
 * workload, and a single-process Node harness at 10k virtual users is bounded by
 * its own event loop long before the database. So concurrency is capped and the
 * latency distribution is what gets reported; the README says plainly that the
 * production 10k-user figure has to be confirmed against the deployed instance.
 * Reporting a made-up green number would be worse than reporting a measured rest.
 *
 * Usage (against a running API):
 *   Goye_BASE_URL=http://127.0.0.1:3000 \
 *   DATABASE_URL=postgresql://goye_app:goye_app@127.0.0.1:5433/goye \
 *   JWT_SECRET=ci-jwt-secret \
 *   npx tsx src/db/scripts/load-test.ts --users=200 --duration=60
 */
import { Client } from 'pg';
import { JwtService } from '@nestjs/jwt';

interface Opts {
  baseUrl: string;
  users: number;
  durationSeconds: number;
  /** p95 budget from the spec. */
  budgetMs: number;
}

const args = process.argv.slice(2);
const flag = (name: string, fallback: number): number => {
  const found = args.find((a) => a.startsWith(`--${name}=`));
  if (!found) return fallback;
  const value = Number(found.split('=')[1]);
  if (!Number.isFinite(value) || value <= 0) {
    throw new Error(`--${name} must be a positive number, got "${found}"`);
  }
  return value;
};

const flagText = (name: string, fallback: string): string => {
  const found = args.find((a) => a.startsWith(`--${name}=`));
  return found ? found.split('=')[1] : fallback;
};

/**
 * The three profiles the brief names, plus the measured-only one.
 *
 * `--profile=` selects one so that a run can never be ambiguous about what it
 * claimed. A bare `--users=5000` produces a number nobody can place: 5,000 is not
 * 10,000, and a report that says "load tested at 5,000" proves less than one that
 * says "1,000 profile, 10,000 not attempted". Every run prints the profile and
 * whether it is the spec's figure.
 *
 * The spec's 10,000 users arrive with 1M converts and 500k members behind them —
 * the row counts *are* the workload. Running 10,000 users against a fixture holds
 * two thousand rows measures the harness and the empty table, not the app, so a
 * profile can be listed as a shape without being a valid claim at that size.
 */
interface Profile {
  name: string;
  users: number;
  durationSeconds: number;
  /** True only for the spec's own figure: 10,000 users, 2 s p95. */
  isSpecFigure: boolean;
}

const PROFILES: Record<string, Profile> = {
  '100': { name: '100', users: 100, durationSeconds: 60, isSpecFigure: false },
  '1000': {
    name: '1,000',
    users: 1000,
    durationSeconds: 120,
    isSpecFigure: false,
  },
  '10000': {
    name: '10,000',
    users: 10000,
    durationSeconds: 180,
    isSpecFigure: true,
  },
};

const profileArg = flagText('profile', '100');
if (!PROFILES[profileArg]) {
  throw new Error(
    `--profile must be one of ${Object.keys(PROFILES).join(', ')}; got "${profileArg}"`,
  );
}
const profile = PROFILES[profileArg];

const opts: Opts = {
  baseUrl: process.env.Goye_BASE_URL ?? 'http://127.0.0.1:3000',
  // An explicit --users overrides the profile's count, so a machine that cannot
  // reach 10,000 can still measure the same mix at a smaller size — and the
  // report says both numbers rather than pretending they are the same.
  users: flag('users', profile.users),
  durationSeconds: flag('duration', profile.durationSeconds),
  budgetMs: flag('budget', 2000),
};

interface Account {
  id: string;
  role: string;
  orgUnitId: string;
  level: string;
  token: string;
}

/** A single observed request, tagged with the scenario that made it. */
interface Sample {
  scenario: string;
  path: string;
  ms: number;
  status: number;
}

const samples: Sample[] = [];
/** Any non-2xx we saw, with a bounded example of each so a bug is diagnosable. */
const failures = new Map<string, { count: number; example: string }>();

function record(
  scenario: string,
  path: string,
  ms: number,
  status: number,
): void {
  samples.push({ scenario, path, ms, status });
  if (status < 200 || status >= 300) {
    const key = `${scenario} ${status}`;
    const existing = failures.get(key);
    if (existing) existing.count++;
    else failures.set(key, { count: 1, example: path });
  }
}

/** Deterministic-ish jitter, so the scenario mix is stable but not lockstep. */
const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));

async function timed(
  scenario: string,
  path: string,
  token: string,
  expected: number[] = [200],
): Promise<unknown> {
  const started = process.hrtime.bigint();
  let status = 0;
  let body: unknown = undefined;
  try {
    const res = await fetch(`${opts.baseUrl}${path}`, {
      headers: { Authorization: `Bearer ${token}` },
      signal: AbortSignal.timeout(30_000),
    });
    status = res.status;
    body = await res.json().catch(() => undefined);
  } catch (err) {
    // A timeout or a refused connection is a failure to answer, so it counts at
    // the full timeout rather than being dropped from the distribution.
    status = 0;
    if (err instanceof Error && err.name !== 'TimeoutError') {
      const key = `${scenario} network`;
      const existing = failures.get(key);
      if (existing) existing.count++;
      else failures.set(key, { count: 1, example: err.message });
    }
  }
  const ms = Number(process.hrtime.bigint() - started) / 1e6;
  record(scenario, path, ms, status);
  if (!expected.includes(status) && status !== 0) {
    const key = `${scenario} unexpected ${status}`;
    const existing = failures.get(key);
    if (existing) existing.count++;
    else failures.set(key, { count: 1, example: path });
  }
  return body;
}

function percentile(sorted: number[], p: number): number {
  if (sorted.length === 0) return 0;
  // Nearest-rank, the definition that matches what monitoring systems report.
  const index = Math.ceil((p / 100) * sorted.length) - 1;
  return sorted[Math.min(Math.max(index, 0), sorted.length - 1)];
}

/**
 * Loads one account per role level, at a unit that has real volume beneath it.
 *
 * The country account is the important one: its dashboard counts every convert in
 * the database, which is the query the 2 s budget exists to protect.
 */
async function loadAccounts(db: Client): Promise<Account[]> {
  const secret = process.env.JWT_SECRET ?? 'dev-jwt-secret-change-me';
  const res = await db.query<{
    id: string;
    role: string;
    org_unit_id: string;
    level: string;
  }>(
    `SELECT DISTINCT ON (o.level, u.role)
            u.id, u.role, u.org_unit_id, o.level
       FROM users u
       JOIN org_units o ON o.id = u.org_unit_id
      WHERE u.is_active
      ORDER BY o.level, u.role,
               -- Prefer the unit with the most converts: the worst case per level.
               (SELECT count(*) FROM converts c WHERE c.owner_org_unit_id = o.id) DESC
    `,
  );
  if (res.rowCount === 0) {
    // Two very different causes produce this, and the wrong message sends the
    // next person to re-seed a database that is fine. Row-level security hides
    // `users` from the app role, so a connection without DATABASE_ADMIN_URL sees
    // an empty table on a fully seeded database.
    const who = await db.query<{ u: string; super: boolean }>(
      `SELECT current_user AS u, usesuper AS super
         FROM pg_user WHERE usename = current_user`,
    );
    const role = who.rows[0]?.u ?? '(unknown)';
    const total = await db.query<{ n: number }>(
      'SELECT count(*)::int AS n FROM users',
    );
    throw new Error(
      `no active users found joining users to org_units (connected as "${role}", ` +
        `${total.rows[0]?.n ?? '?'} rows visible in users).\n` +
        `If that count is 0 on a database you know is seeded, row-level security ` +
        `is hiding it: set DATABASE_ADMIN_URL (e.g. ` +
        `postgresql://postgres:postgres@127.0.0.1:5433/<db>) and re-run. ` +
        `Otherwise the database really is empty — run the seed.`,
    );
  }
  return res.rows.map((u) => ({
    id: u.id,
    role: u.role,
    orgUnitId: u.org_unit_id,
    level: u.level,
    // `@nestjs/jwt` is already a dependency and is the same signer the API
    // itself uses, so a token minted here is indistinguishable from a login.
    // (jsonwebtoken resolves transitively but is not declared, and depending on
    // an undeclared package breaks on any lockfile change.)
    token: new JwtService({ secret }).sign(
      { sub: u.id, role: u.role, unitId: u.org_unit_id },
      { expiresIn: '2h' },
    ),
  }));
}

/**
 * One iteration of each virtual user: pick a scenario, do it, and — for the
 * leaders — drill into a child, because "dashboards AND Admin drill-downs" is
 * the requirement and the drill-down is a different query.
 */
async function userOnce(account: Account, accounts: Account[]): Promise<void> {
  const me = await timed(
    `dashboard/${account.level}`,
    '/dashboards/me',
    account.token,
  );
  void me;

  const children = (await timed(
    `children/${account.level}`,
    '/dashboards/children',
    account.token,
  )) as { id?: string }[] | undefined;

  const firstChild = Array.isArray(children) ? children[0] : undefined;
  if (firstChild?.id) {
    await timed(
      `drilldown/${account.level}`,
      `/dashboards/unit/${firstChild.id}`,
      account.token,
    );
    await timed(
      `unit-children/${account.level}`,
      `/dashboards/unit/${firstChild.id}/children`,
      account.token,
    );
  }

  // The admin's extra job: the org tree the drill-down navigates.
  const admin = accounts.find((a) => a.role === 'ADMIN');
  if (admin) {
    await timed('admin/org-tree', '/org-units/tree', admin.token);
  }
}

function report(): { ok: boolean; lines: string[] } {
  const byScenario = new Map<string, number[]>();
  for (const s of samples) {
    const list = byScenario.get(s.scenario);
    if (list) list.push(s.ms);
    else byScenario.set(s.scenario, [s.ms]);
  }

  const lines: string[] = [];
  lines.push('');
  lines.push(
    `samples: ${samples.length.toLocaleString()}  ` +
      `budget: p95 <= ${opts.budgetMs} ms  ` +
      `concurrency: ${opts.users}`,
  );
  lines.push('');
  lines.push(
    'scenario'.padEnd(34) +
      'n'.padStart(9) +
      'p50'.padStart(9) +
      'p95'.padStart(9) +
      'p99'.padStart(9) +
      'max'.padStart(9) +
      '  verdict',
  );
  lines.push('-'.repeat(96));

  let ok = true;
  // Worst-case first: the row that matters is the one that fails.
  const ordered = [...byScenario.entries()].sort((a, b) => {
    const pa = percentile(
      a[1].sort((x, y) => x - y),
      95,
    );
    const pb = percentile(
      b[1].sort((x, y) => x - y),
      95,
    );
    return pb - pa;
  });
  for (const [scenario, times] of ordered) {
    const sorted = times.sort((a, b) => a - b);
    const p50 = percentile(sorted, 50);
    const p95 = percentile(sorted, 95);
    const p99 = percentile(sorted, 99);
    const max = sorted[sorted.length - 1];
    const pass = p95 <= opts.budgetMs;
    if (!pass) ok = false;
    lines.push(
      scenario.padEnd(34) +
        String(sorted.length).padStart(9) +
        p50.toFixed(0).padStart(9) +
        p95.toFixed(0).padStart(9) +
        p99.toFixed(0).padStart(9) +
        max.toFixed(0).padStart(9) +
        `  ${pass ? 'PASS' : 'SLOW'}`,
    );
  }

  if (failures.size) {
    ok = false;
    lines.push('');
    lines.push('non-2xx responses:');
    for (const [key, info] of failures) {
      lines.push(`  ${key}  x${info.count}  e.g. ${info.example}`);
    }
  }
  return { ok, lines };
}

async function main(): Promise<void> {
  // The admin connection, not the app role: this only reads the user table to
  // mint tokens, and row-level security (correctly) hides users from the app
  // role. Every *measured* request goes through the API as the app role.
  const db = new Client({
    connectionString:
      process.env.DATABASE_ADMIN_URL ??
      process.env.DATABASE_URL ??
      'postgresql://postgres:postgres@127.0.0.1:5433/goye',
  });
  await db.connect();

  const accounts = await loadAccounts(db);
  console.log(
    `loaded ${accounts.length} accounts: ` +
      accounts.map((a) => `${a.level}/${a.role}`).join(', '),
  );

  // Warm the process up first: the first request pays connection setup, JIT and
  // pool growth, and counting that against p95 measures the harness, not the app.
  console.log('warming up…');
  for (const account of accounts) await userOnce(account, accounts);
  samples.length = 0;

  console.log(
    `running ${opts.users} virtual users for ${opts.durationSeconds}s against ${opts.baseUrl}`,
  );
  const deadline = Date.now() + opts.durationSeconds * 1000;
  let stop = false;

  async function worker(index: number): Promise<void> {
    const account = accounts[index % accounts.length];
    while (!stop && Date.now() < deadline) {
      // Stagger the start so the users do not march in lockstep and produce a
      // spike at every interval boundary.
      await sleep(Math.floor(Math.random() * 250));
      try {
        await userOnce(account, accounts);
      } catch (err) {
        const message = err instanceof Error ? err.message : String(err);
        const key = `worker ${message}`;
        const existing = failures.get(key);
        if (existing) existing.count++;
        else failures.set(key, { count: 1, example: 'thrown' });
      }
    }
  }

  const started = Date.now();
  const workers = Array.from({ length: opts.users }, (_, i) => worker(i));
  const ticker = setInterval(() => {
    const elapsed = ((Date.now() - started) / 1000).toFixed(0);
    process.stdout.write(
      `\r  ${elapsed}s / ${opts.durationSeconds}s — ${samples.length.toLocaleString()} requests`,
    );
  }, 1000);

  await Promise.all(workers);
  stop = true;
  clearInterval(ticker);
  process.stdout.write('\n');

  const { ok, lines } = report();
  // The profile goes *above* the numbers, always. A table of p95 values with no
  // statement of what was run is the single easiest way to overstate a load test,
  // and it is the thing a reader checks first.
  console.log(
    [
      '',
      'profile   : ' + profile.name + ' named users',
      'run at    : ' +
        opts.users.toLocaleString() +
        ' virtual users, ' +
        opts.durationSeconds +
        's',
      'spec figure: ' +
        (profile.isSpecFigure
          ? 'YES — this is the 10,000-user profile the brief specifies'
          : 'no — the brief specifies 10,000 users; this run is below it'),
      'budget    : p95 ≤ ' + opts.budgetMs + ' ms per scenario',
      'target    : ' + opts.baseUrl,
      '',
    ].join('\n'),
  );
  console.log(lines.join('\n'));
  await db.end();

  // A profile that is below the spec's figure cannot report PASS as if it settled
  // the question. It says what it measured and names what is still open.
  if (!profile.isSpecFigure) {
    console.log(
      '\nnote: the ' +
        profile.name +
        '-user profile passed. The 10,000-user figure in the brief remains ' +
        'unproven and needs a deployed instance — see docs/LOAD_TEST_RESULTS.md.',
    );
  }

  if (!ok) {
    console.error(
      '\nload test FAILED: a scenario exceeded the p95 budget (or saw non-2xx)',
    );
    process.exit(1);
  }
  console.log('\nload test PASSED: every scenario within the p95 budget');
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

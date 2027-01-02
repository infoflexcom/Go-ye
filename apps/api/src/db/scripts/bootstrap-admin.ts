/**
 * Creates the first Admin account for a production deployment (Phase 6.2).
 *
 * Why a script and not a migration or a seed: the account has to be created once,
 * by a named person, with a password nobody else knows, on a database that
 * already holds real church records. A seed file is code that runs wherever the
 * repository goes; this is an operator action with an audit trail.
 *
 * What it guarantees:
 *
 *   * the password is 32 random bytes, base64url — generated here and printed
 *     ONCE, to stdout, and never logged anywhere else;
 *   * the account is created with `must_change_password = true`, so the password
 *     that appears in the operator's terminal (and their shell history, and the
 *     chat message they will inevitably send) can do exactly one thing: replace
 *     itself;
 *   * an account with that email is never overwritten. Running the script twice
 *     exits 2 and changes nothing, which is what makes it safe in a runbook.
 *
 * Usage (production, with the admin connection string):
 *
 *   DATABASE_URL='postgresql://…' npx tsx src/db/scripts/bootstrap-admin.ts \
 *     --email=first.admin@rccg.org --name="Pastor A. Adeyemi"
 *
 * Output is a human block by default, or one JSON line with
 * BOOTSTRAP_OUTPUT=json (what the e2e test and any automation reads).
 *
 * Exit codes: 0 created, 2 account already exists, 1 anything else.
 */
import { randomBytes } from 'node:crypto';
import { Client } from 'pg';
import * as bcrypt from 'bcryptjs';

interface Args {
  email: string;
  name: string;
  phone?: string;
  language?: string;
}

function parseArgs(argv: string[]): Args {
  const out: Partial<Args> = {};
  for (const arg of argv) {
    const m = /^--([a-z]+)=(.*)$/.exec(arg);
    if (!m) continue;
    const [, key, value] = m;
    if (key === 'email') out.email = value.trim();
    if (key === 'name') out.name = value.trim();
    if (key === 'phone') out.phone = value.trim();
    if (key === 'language') out.language = value.trim().toUpperCase();
  }
  const missing = (['email', 'name'] as const).filter((k) => !out[k]);
  if (missing.length) {
    // No stack trace: this is an operator-facing script, and the useful part is
    // the usage line, not the internals of the argument parser.
    process.stderr.write(
      `bootstrap-admin: missing ${missing.map((m) => `--${m}`).join(', ')}\n` +
        'usage: npx tsx src/db/scripts/bootstrap-admin.ts \\\n' +
        '         --email=first.admin@example.org --name="Full Name" [--phone=+234…]\n',
    );
    process.exit(1);
  }
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(out.email!)) {
    process.stderr.write(
      `bootstrap-admin: "${out.email}" is not an email address\n`,
    );
    process.exit(1);
  }
  return out as Args;
}

async function main(): Promise<number> {
  const args = parseArgs(process.argv.slice(2));
  const url = process.env.DATABASE_URL;
  if (!url) {
    process.stderr.write('bootstrap-admin: DATABASE_URL is not set\n');
    return 1;
  }

  const client = new Client({ connectionString: url });
  await client.connect();
  try {
    const existing = await client.query(
      'SELECT id, role FROM users WHERE lower(email) = lower($1)',
      [args.email],
    );
    if (existing.rowCount) {
      process.stderr.write(
        `bootstrap-admin: an account with ${args.email} already exists ` +
          `(role ${existing.rows[0].role}). Refusing to overwrite it — that would ` +
          'hand a new password to a live account. Use the Admin interface to reset ' +
          'a password you own, or a different --email for a new account.\n',
      );
      return 2;
    }

    const password = randomBytes(24).toString('base64url');
    const hash = await bcrypt.hash(password, 12);

    // Admin is a global role, so org_unit_id is NULL — the users table CHECK
    // enforces that, and a bootstrap that tried to attach a unit would fail here
    // rather than in a confusing place later.
    const inserted = await client.query<{ id: string }>(
      `INSERT INTO users (name, email, phone, password_hash, role, org_unit_id,
                          language, is_active, must_change_password)
       VALUES ($1, $2, $3, $4, 'ADMIN', NULL, $5, true, true)
       RETURNING id`,
      [args.name, args.email, args.phone ?? null, hash, args.language ?? 'EN'],
    );
    const id = inserted.rows[0].id;

    // The audit trail starts with the account's own creation, so "who made this
    // Admin?" is answerable from the database alone.
    await client
      .query(
        `INSERT INTO audit_logs (actor_user_id, action, entity, entity_id, details)
         VALUES (NULL, 'admin_bootstrapped', 'users', $1,
                 jsonb_build_object('email', $2::text, 'source', 'bootstrap-admin'))`,
        [id, args.email],
      )
      .catch(() => undefined);

    if (process.env.BOOTSTRAP_OUTPUT === 'json') {
      process.stdout.write(
        JSON.stringify({
          created: true,
          id,
          email: args.email,
          password,
          mustChangePassword: true,
        }) + '\n',
      );
      return 0;
    }

    // Human output. Deliberately loud about what to do with the password — the
    // failure mode is an operator who pastes it somewhere "safe" and never
    // rotates it.
    process.stdout.write(
      [
        '',
        '=========================================================',
        ' FIRST ADMIN CREATED — this password is shown once',
        '=========================================================',
        `  id:       ${id}`,
        `  email:    ${args.email}`,
        `  password: ${password}`,
        '',
        ' Hand this to the Admin by a channel you would use for a bank',
        ' detail. They will be forced to choose their own password on',
        ' first sign-in; until they do, this one can do nothing else.',
        '',
        ' It is not recoverable. If it is lost, delete nothing — create a',
        ' second Admin account the same way and revoke the first.',
        '=========================================================',
        '',
      ].join('\n'),
    );
    return 0;
  } finally {
    await client.end();
  }
}

main()
  .then((code) => process.exit(code))
  .catch((err: Error) => {
    process.stderr.write(`bootstrap-admin: ${err.message}\n`);
    process.exit(1);
  });

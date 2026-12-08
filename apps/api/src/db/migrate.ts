import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { Client } from 'pg';

const MIGRATIONS_DIR = join(__dirname, 'migrations');

export async function migrate(client: Client): Promise<string[]> {
  await client.query(`
    CREATE TABLE IF NOT EXISTS schema_migrations (
      filename   text PRIMARY KEY,
      applied_at timestamptz NOT NULL DEFAULT now()
    )
  `);

  const applied = new Set(
    (
      await client.query<{ filename: string }>(
        'SELECT filename FROM schema_migrations',
      )
    ).rows.map((r) => r.filename),
  );

  const files = readdirSync(MIGRATIONS_DIR)
    .filter((f) => f.endsWith('.sql'))
    .sort();

  const ran: string[] = [];
  for (const filename of files) {
    if (applied.has(filename)) continue;
    const sql = readFileSync(join(MIGRATIONS_DIR, filename), 'utf8');
    await client.query('BEGIN');
    try {
      await client.query(sql);
      await client.query(
        'INSERT INTO schema_migrations (filename) VALUES ($1)',
        [filename],
      );
      await client.query('COMMIT');
      ran.push(filename);
    } catch (err) {
      await client.query('ROLLBACK');
      throw new Error(
        `migration ${filename} failed: ${(err as Error).message}`,
      );
    }
  }
  return ran;
}

/** Drop everything this project created (test + local reset helper). */
export async function resetDatabase(client: Client): Promise<void> {
  await client.query(`
    DROP TABLE IF EXISTS
      device_tokens, message_usage, consent_events, erasure_requests,
      retention_policy,
      unit_stats, sync_events, audit_logs, tract_shares, tracts, stage_history,
      followup_logs, followup_tasks, members, converts, refresh_tokens, otp_codes,
      users, org_units, schema_migrations
    CASCADE
  `);
  await client.query(`
    DROP TYPE IF EXISTS media_type, task_status, task_kind, convert_status,
      convert_stage, user_role, org_level CASCADE
  `);
  await client.query(
    'DROP FUNCTION IF EXISTS org_level_rank(org_level) CASCADE',
  );
}

/**
 * DDL belongs to the owner role, not the API role: `goye_app` is deliberately
 * NOSUPERUSER/NOBYPASSRLS so RLS applies to it, and it holds no CREATE on
 * `public`. Migrations therefore run as DATABASE_ADMIN_URL when that is set.
 */
function migrationUrl(): string {
  const url = process.env.DATABASE_ADMIN_URL || process.env.DATABASE_URL;
  if (!url) {
    console.error('DATABASE_URL (or DATABASE_ADMIN_URL) is required');
    process.exit(1);
  }
  return url;
}

// CLI: tsx src/db/migrate.ts
if (require.main === module) {
  const client = new Client({ connectionString: migrationUrl() });
  client
    .connect()
    .then(() => migrate(client))
    .then((ran) => {
      console.log(
        ran.length ? `applied: ${ran.join(', ')}` : 'nothing to apply',
      );
      return client.end();
    })
    .catch(async (err) => {
      console.error(err.message);
      await client.end().catch(() => undefined);
      process.exit(1);
    });
}

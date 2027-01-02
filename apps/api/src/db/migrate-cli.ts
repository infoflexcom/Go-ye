/**
 * Migration entry point used by the container entrypoint.
 *
 * Kept separate from `migrate.ts` so the module has no side effects when it is
 * imported by the seed script or by tests.
 */
import { Client } from 'pg';
import { migrate } from './migrate';

async function main(): Promise<void> {
  // DDL runs as the schema owner: the API role is NOSUPERUSER/NOBYPASSRLS and
  // holds no CREATE on `public`, by design.
  const url = process.env.DATABASE_ADMIN_URL || process.env.DATABASE_URL;
  if (!url) {
    console.error(
      'DATABASE_URL (or DATABASE_ADMIN_URL) is required to migrate',
    );
    process.exit(1);
  }
  const client = new Client({ connectionString: url });
  await client.connect();
  try {
    const applied = await migrate(client);
    console.log(
      applied.length ? `applied: ${applied.join(', ')}` : 'nothing to apply',
    );
  } finally {
    await client.end();
  }
}

void main().catch((err) => {
  console.error('migration failed:', err.message);
  process.exit(1);
});

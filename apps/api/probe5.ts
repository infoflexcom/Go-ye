import { buildFixture } from './test/hierarchy/fixture';
import { Client } from 'pg';
import { DbService } from './src/db/db.service';

(async () => {
  const admin = new Client({ connectionString: process.env.DATABASE_ADMIN_URL });
  await admin.connect();
  const { users } = await buildFixture(admin);
  console.log('fixture countryA phone', users.countryA.phone);

  const db = new DbService();
  await (db as any).onModuleInit();
  const exists = await db.asSystem(async (c) => {
    const r = await c.query('SELECT count(*)::int n, min(phone) p FROM users');
    return r.rows[0];
  });
  console.log('pool sees:', exists);
  console.log('pool user:', JSON.stringify((await (db as any).adminPool.query('select current_user')).rows));
  await (db as any).onModuleDestroy();
  await admin.end();
})().catch((e) => console.log('ERR', e.message));

import request from 'supertest';
import { createApp } from './src/main';
import { Client } from 'pg';

(async () => {
  const admin = new Client({ connectionString: process.env.DATABASE_ADMIN_URL });
  await admin.connect();
  const u = await admin.query("select id,email,role from users limit 3");
  console.log('users in db:', u.rows);
  const { app } = await createApp();
  await app.init();
  const r = await request(app.getHttpServer())
    .post('/auth/login')
    .send({ email: 'admin@goye.test', password: 'GoYeAdminPass2026' });
  console.log('status', r.status, JSON.stringify(r.body).slice(0, 200));
  await app.close();
  await admin.end();
})().catch((e) => console.log('FATAL', e.message));

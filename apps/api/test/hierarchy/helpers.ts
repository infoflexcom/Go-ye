import { INestApplication } from '@nestjs/common';
import { Client } from 'pg';
import request from 'supertest';

/**
 * Two connections, deliberately different:
 *  - ADMIN_DATABASE_URL: superuser, used only to BUILD the fixture (truncate,
 *    insert, refresh stats). Superusers bypass RLS, so this must never be the
 *    role the API runs as.
 *  - DATABASE_URL: the restricted `goye_app` login the API uses, which is
 *    subject to every RLS policy. Tests that pass here prove the policies work.
 */
// Same precedence as setup-env.ts: explicit TEST_* override, then whatever the
// environment provides (CI service, compose, .env), then the local default.
// Hard-coding these made the fixture and the app under test talk to two
// different databases, which surfaced as blanket 401s.
const DEFAULT_ADMIN_URL = 'postgresql://postgres:postgres@localhost:5433/goye';
const DEFAULT_APP_URL = 'postgresql://goye_app:goye_app@localhost:5433/goye';

export const ADMIN_DATABASE_URL =
  process.env.TEST_ADMIN_DATABASE_URL ??
  process.env.DATABASE_ADMIN_URL ??
  DEFAULT_ADMIN_URL;

export const DATABASE_URL =
  process.env.TEST_DATABASE_URL ?? process.env.DATABASE_URL ?? DEFAULT_APP_URL;

export interface TestUnit {
  id: string;
  name: string;
  level: string;
  path: string;
  parent_id: string | null;
}

export interface TestUser {
  id: string;
  role: string;
  email: string | null;
  phone: string | null;
  org_unit_id: string | null;
}

export interface Ctx {
  app: INestApplication;
  db: Client;
  fixture: Fixture;
}

export interface Fixture {
  admin: TestUser;
  units: Record<string, Record<string, TestUnit>>;
  users: Record<string, TestUser>;
}

/**
 * Auth helper: admin logs in with email/password; everyone else logs in with
 * the real OTP flow (request -> read mock SMS -> verify). No token forging, so
 * the tests exercise the same path a parish leader uses.
 */
export async function login(
  ctx: Ctx,
  who: keyof Fixture['users'],
): Promise<string> {
  const user = ctx.fixture.users[who];

  if (user.role === 'ADMIN') {
    const res = await request(ctx.app.getHttpServer())
      .post('/auth/login')
      .send({
        email: user.email,
        password: process.env.SEED_ADMIN_PASSWORD ?? 'GoYeAdminPass2026',
      })
      .expect(200);
    return res.body.accessToken;
  }

  const otpRes = await request(ctx.app.getHttpServer())
    .post('/auth/otp/request')
    .send({ phone: user.phone });
  if (otpRes.status !== 200) {
    throw new Error(
      `otp/request failed ${otpRes.status}: ${JSON.stringify(otpRes.body)}`,
    );
  }

  // The provider instance the running app actually used (not a fresh module copy).
  // It is bound to the SMS_PROVIDER token, so look it up by that token.
  const provider = await import('../../src/auth/sms.provider');
  const sms = ctx.app.get<InstanceType<typeof provider.ChannelSmsProvider>>(
    provider.SMS_PROVIDER,
  );
  const code = sms.lastCodeFor(user.phone!);
  if (!code) throw new Error(`no OTP captured for ${user.phone}`);

  const res = await request(ctx.app.getHttpServer())
    .post('/auth/otp/verify')
    .send({ phone: user.phone, code })
    .expect(200);
  return res.body.accessToken;
}

export const auth = (token: string) => ({ Authorization: `Bearer ${token}` });

export function makeCtx(
  app: INestApplication,
  db: Client,
  fixture: Fixture,
): Ctx {
  return { app, db, fixture };
}

/** Ground truth straight from SQL, used to check every dashboard number. */
export async function sqlCount(
  db: Client,
  table: 'converts' | 'members',
  unitPath: string,
  opts: { direct?: boolean } = {},
): Promise<number> {
  const unitColumn = table === 'converts' ? 'owner_org_unit_id' : 'org_unit_id';
  const activeFilter =
    table === 'converts' ? "AND c.status = 'active'" : 'AND m.is_active';
  const alias = table === 'converts' ? 'c' : 'm';
  const sql = opts.direct
    ? `SELECT count(*)::int AS n FROM ${table} ${alias}
         JOIN org_units o ON o.id = ${alias}.${unitColumn}
        WHERE o.path = $1::ltree ${activeFilter}`
    : `SELECT count(*)::int AS n FROM ${table} ${alias}
         JOIN org_units o ON o.id = ${alias}.${unitColumn}
        WHERE o.path <@ $1::ltree ${activeFilter}`;
  const res = await db.query(sql, [unitPath]);
  return res.rows[0].n as number;
}

/**
 * PHASE 4.4 — SECURITY HARDENING, against real Postgres.
 *
 * Three promises this file exists to keep:
 *
 *  1. Guessing a password costs the attacker. Failures are counted in the
 *     database, so they survive a restart and are shared by every API instance —
 *     an in-memory counter would reset on deploy and let a guesser start again.
 *  2. A read of one person's record leaves a trail, and an Admin can read that
 *     trail back. Without this, "who opened my data?" has no answer.
 *  3. Row-Level Security is real: the same query run on the app connection with no
 *     identity returns nothing, so a bug that forgets `asUser` fails closed
 *     instead of leaking the whole church.
 */
import { INestApplication } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { Client } from 'pg';
import request from 'supertest';
import { createApp } from '../../src/app.module.app';
import {
  ADMIN_DATABASE_URL,
  auth,
  Ctx,
  DATABASE_URL,
  Fixture,
  login,
  makeCtx,
} from './helpers';
import { buildFixture } from './fixture';

jest.setTimeout(120_000);

describe('Security hardening (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let ctx: Ctx;
  let fixture: Fixture;
  let admin: string;
  let parish: string;
  let parishUnitId: string;

  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    const built = await buildFixture(db);
    fixture = { admin: built.admin, units: built.units, users: built.users };

    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);
    parishUnitId = fixture.users.parish1!.org_unit_id;

    admin = await login(ctx, 'admin');
    parish = await login(ctx, 'parish1');
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  /** A fresh, unlocked password account, so one test cannot disturb another. */
  async function freshUser(): Promise<{ id: string; email: string }> {
    const email = `lock-${randomUUID().slice(0, 8)}@goye.test`;
    const res = await http().post('/users').set(auth(admin)).send({
      name: 'Lock Target',
      email,
      password: 'GoYeTargetPass2026',
      role: 'PARISH_PASTOR_ADMIN',
      orgUnitId: parishUnitId,
    });
    if (res.status !== 201) {
      throw new Error(
        `create user failed ${res.status}: ${JSON.stringify(res.body)}`,
      );
    }
    return { id: res.body.id, email };
  }

  const signIn = (email: string, password: string) =>
    http().post('/auth/login').send({ email, password });

  // ------------------------------------------------------------- lockout

  it('locks an account on the fifth wrong password, and says so', async () => {
    const { email } = await freshUser();

    for (let attempt = 1; attempt <= 4; attempt++) {
      // A wrong password is a 401 with no hint of how many tries are left: the
      // count itself is useful to an attacker.
      await signIn(email, 'definitely-wrong-1').expect(401);
    }

    // The fifth failure also answers 401 (it was a failure), but it arms the lock.
    await signIn(email, 'definitely-wrong-5').expect(401);

    const blocked = await signIn(email, 'GoYeTargetPass2026').expect(403);
    expect(blocked.body.message).toMatch(/locked/i);
  });

  it('records the lock in the database, not in memory', async () => {
    const { id, email } = await freshUser();
    for (let i = 0; i < 5; i++) await signIn(email, 'wrong-password-x');

    // Read the row straight from SQL: this is the restart-proof part. An
    // in-memory counter would leave these columns untouched.
    const row = await db.query<{
      failed_logins: number;
      locked_until: Date | null;
    }>('SELECT failed_logins, locked_until FROM users WHERE id = $1', [id]);
    expect(row.rows[0]!.failed_logins).toBeGreaterThanOrEqual(5);
    expect(row.rows[0]!.locked_until).not.toBeNull();
  });

  it('lets the user back in once the lock has expired', async () => {
    const { id, email } = await freshUser();
    for (let i = 0; i < 5; i++) await signIn(email, 'wrong-password-y');
    await signIn(email, 'GoYeTargetPass2026').expect(403);

    // Move the clock instead of waiting 15 minutes.
    await db.query(
      `UPDATE users SET locked_until = now() - interval '1 minute' WHERE id = $1`,
      [id],
    );

    const ok = await signIn(email, 'GoYeTargetPass2026').expect(200);
    expect(ok.body.accessToken).toBeTruthy();

    // A successful sign-in clears the counter: one expired lock must not leave the
    // account one failure away from the next one.
    const row = await db.query<{ failed_logins: number }>(
      'SELECT failed_logins FROM users WHERE id = $1',
      [id],
    );
    expect(row.rows[0]!.failed_logins).toBe(0);
  });

  it('lets an Admin clear a lock, and audits that they did', async () => {
    const { id, email } = await freshUser();
    for (let i = 0; i < 5; i++) await signIn(email, 'wrong-password-z');

    const unlock = await http()
      .post(`/security/users/${id}/unlock`)
      .set(auth(admin))
      .expect(201);
    expect(unlock.body.ok).toBe(true);
    expect(unlock.body.clearedFailures).toBeGreaterThanOrEqual(5);

    await signIn(email, 'GoYeTargetPass2026').expect(200);

    const trail = await db.query(
      `SELECT 1 FROM audit_logs
        WHERE entity = 'users' AND entity_id = $1
          AND details->>'unlocked' = 'true'`,
      [id],
    );
    expect(trail.rowCount).toBe(1);
  });

  it('refuses the unlock to a non-Admin', async () => {
    const { id } = await freshUser();
    await http()
      .post(`/security/users/${id}/unlock`)
      .set(auth(parish))
      .expect(403);
  });

  // --------------------------------------------------------- settings + headers

  it('publishes the security settings to an Admin only', async () => {
    const res = await http()
      .get('/security/settings')
      .set(auth(admin))
      .expect(200);

    const keys = (res.body.settings as Array<{ key: string }>).map(
      (s) => s.key,
    );
    expect(keys).toEqual(
      expect.arrayContaining([
        'lockout_threshold',
        'lockout_minutes',
        'min_password_length',
        'require_https',
      ]),
    );
    // Problems is always an array; in the test environment the JWT secret is the
    // dev default, so it is expected to name it rather than to be empty.
    expect(Array.isArray(res.body.problems)).toBe(true);

    await http().get('/security/settings').set(auth(parish)).expect(403);
  });

  it('sends the hardening headers on every response', async () => {
    const res = await http().get('/health').expect(200);
    expect(res.headers['x-content-type-options']).toBe('nosniff');
    expect(res.headers['x-frame-options']).toBeDefined();
    // The API serves no HTML, so no CSP is published — but the referrer must not
    // leak API URLs to third parties.
    expect(res.headers['referrer-policy']).toBeDefined();
    expect(res.headers['x-powered-by']).toBeUndefined();
  });

  // ---------------------------------------------------------------- read audit

  it('records who opened one person’s record', async () => {
    const created = await http()
      .post('/converts')
      .set(auth(parish))
      .send({
        fullName: 'Audited Person',
        phone: `+23481${String(Date.now()).slice(-8)}`,
        gender: 'female',
        ageRange: '25-34',
        address: '12 Audit Way',
        consentGiven: true,
        ownerOrgUnitId: parishUnitId,
      })
      .expect(201);

    await http()
      .get(`/converts/${created.body.id}`)
      .set(auth(parish))
      .expect(200);

    const rows = await db.query<{ action: string; actor_user_id: string }>(
      `SELECT action, actor_user_id FROM audit_logs
        WHERE entity = 'converts' AND entity_id = $1 AND action = 'view_convert'`,
      [created.body.id],
    );
    expect(rows.rowCount).toBe(1);
    expect(rows.rows[0]!.actor_user_id).toBe(fixture.users.parish1!.id);
  });

  it('records an export as a disclosure, not just a read', async () => {
    const created = await http()
      .post('/members')
      .set(auth(parish))
      .send({
        fullName: 'Exported Person',
        phone: `+23482${String(Date.now()).slice(-8)}`,
        gender: 'male',
        address: '9 Export Row',
        orgUnitId: parishUnitId,
      })
      .expect(201);

    await http()
      .get(`/privacy/members/${created.body.id}/export`)
      .set(auth(parish))
      .expect(200);

    const rows = await db.query<{ action: string; details: unknown }>(
      `SELECT action, details FROM audit_logs
        WHERE entity = 'members' AND entity_id = $1`,
      [created.body.id],
    );
    expect(rows.rows.some((r) => r.action === 'view_person_export')).toBe(true);
  });

  it('does not write an audit row for a list screen', async () => {
    const before = await db.query<{ n: string }>(
      `SELECT count(*)::text AS n FROM audit_logs WHERE action = 'view_convert'`,
    );
    await http().get('/converts').set(auth(parish)).expect(200);
    const after = await db.query<{ n: string }>(
      `SELECT count(*)::text AS n FROM audit_logs WHERE action = 'view_convert'`,
    );
    // D-30: lists are not audited row by row — 200 converts would mean 200 rows
    // per screen and a second copy of the personal data with worse protection.
    expect(after.rows[0]!.n).toBe(before.rows[0]!.n);
  });

  // ------------------------------------------------------------- RLS fails closed

  it('returns no rows when the app connection has no identity set', async () => {
    const blind = new Client({
      connectionString: DATABASE_URL,
    });
    await blind.connect();
    try {
      for (const table of ['converts', 'members', 'consent_events', 'users']) {
        const res = await blind.query(
          `SELECT count(*)::int AS n FROM ${table}`,
        );
        // Not "some rows": zero. Every policy is scoped by app_user_id, so a
        // missing identity must filter everything out.
        expect({ table, n: res.rows[0].n }).toEqual({ table, n: 0 });
      }
    } finally {
      await blind.end();
    }
  });
});

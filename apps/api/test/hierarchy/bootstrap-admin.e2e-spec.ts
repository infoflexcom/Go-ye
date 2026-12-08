/**
 * PHASE 6.2 — the bootstrap Admin account, end to end.
 *
 * The scenario, in the order an operator and the first Admin would live it:
 *
 *   1. an operator runs `npm run bootstrap:admin` (a real script, run below as a
 *      child process — not a copy of its logic) and gets a random password once;
 *   2. that account signs in and holds a session that can do exactly one thing;
 *   3. any other call is refused with a code the app can translate, even though
 *      the token itself is valid;
 *   4. the Admin chooses their own password; the restricted token is worthless
 *      afterwards and every other session for the account is revoked;
 *   5. the account works normally, and the bootstrap password no longer does.
 *
 * Nothing here forges a token or writes the flag by hand: if the bootstrap script
 * regresses, the first step fails and the rest never runs.
 */
import { execFileSync } from 'node:child_process';
import { join } from 'node:path';
import { INestApplication } from '@nestjs/common';
import { Client } from 'pg';
import request from 'supertest';
import { createApp } from '../../src/app.module.app';
import { ADMIN_DATABASE_URL } from './helpers';

jest.setTimeout(180_000);

const API_ROOT = join(__dirname, '..', '..');
const BOOTSTRAP_EMAIL = 'bootstrap.admin@goye.test';
const BOOTSTRAP_NAME = 'First Administrator';
const NEW_PASSWORD = 'green-palm-branch-2026';

interface BootstrapResult {
  email: string;
  password: string;
  created: boolean;
}

describe('Bootstrap Admin: forced password change (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let bootstrap: BootstrapResult;

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    // The script refuses to run against an account that already exists, so a
    // row left by an interrupted run would make this suite fail for the wrong
    // reason. Delete only this test's own account.
    await db.query('DELETE FROM users WHERE lower(email) = lower($1)', [
      BOOTSTRAP_EMAIL,
    ]);

    // Run the real script. Its output is JSON on one line; the password is
    // random per run, which is the property being tested as much as the rest.
    const stdout = execFileSync(
      'npx',
      [
        'tsx',
        'src/db/scripts/bootstrap-admin.ts',
        `--email=${BOOTSTRAP_EMAIL}`,
        `--name=${BOOTSTRAP_NAME}`,
      ],
      {
        cwd: API_ROOT,
        env: {
          ...process.env,
          DATABASE_URL: ADMIN_DATABASE_URL,
          BOOTSTRAP_OUTPUT: 'json',
        },
        encoding: 'utf8',
      },
    );
    bootstrap = JSON.parse(stdout.trim().split('\n').pop() ?? '{}');

    const created = await createApp();
    app = created.app;
    await app.init();
  });

  afterAll(async () => {
    await db.query('DELETE FROM users WHERE lower(email) = lower($1)', [
      BOOTSTRAP_EMAIL,
    ]);
    await app?.close();
    await db.end();
  });

  it('creates an Admin whose password was generated, not typed', () => {
    expect(bootstrap.created).toBe(true);
    expect(bootstrap.email).toBe(BOOTSTRAP_EMAIL);
    // 24 bytes base64url ≈ 32 characters: enough that the operator cannot
    // remember it, which is the point — it is meant to be thrown away.
    expect(bootstrap.password.length).toBeGreaterThanOrEqual(24);
  });

  it('stores the account with must_change_password set and no known password', async () => {
    const row = await db.query<{
      must_change_password: boolean;
      password_changed_at: string | null;
      role: string;
      org_unit_id: string | null;
      password_hash: string;
    }>(
      `SELECT must_change_password, password_changed_at, role, org_unit_id, password_hash
         FROM users WHERE lower(email) = lower($1)`,
      [BOOTSTRAP_EMAIL],
    );
    expect(row.rowCount).toBe(1);
    expect(row.rows[0].must_change_password).toBe(true);
    expect(row.rows[0].password_changed_at).toBeNull();
    expect(row.rows[0].role).toBe('ADMIN');
    // Admin is a global role: it must not be attached to an org unit.
    expect(row.rows[0].org_unit_id).toBeNull();
    // Stored hashed, never in the clear.
    expect(row.rows[0].password_hash).not.toBe(bootstrap.password);
    expect(row.rows[0].password_hash.startsWith('$2')).toBe(true);
  });

  it('signs in and reports that a change is required', async () => {
    const res = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: bootstrap.password })
      .expect(200);
    expect(res.body.mustChangePassword).toBe(true);
    expect(res.body.user.mustChangePassword).toBe(true);
    expect(res.body.accessToken).toBeTruthy();
  });

  it('refuses every route but the password change with a translatable code', async () => {
    const login = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: bootstrap.password })
      .expect(200);
    const token = login.body.accessToken;

    // A spread of surfaces, not just one: a restricted session must not read the
    // convert register, the hierarchy, the dashboards or the admin summary.
    const routes = [
      '/converts',
      '/org-units',
      '/dashboards/me',
      '/admin/summary',
      '/users',
    ];
    for (const path of routes) {
      const res = await request(app.getHttpServer())
        .get(path)
        .set('authorization', `Bearer ${token}`);
      expect({ path, status: res.status }).toEqual({ path, status: 403 });
      expect(res.body.code).toBe('password_change_required');
    }
  });

  it('rejects the change when the current password is wrong', async () => {
    const login = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: bootstrap.password })
      .expect(200);

    const res = await request(app.getHttpServer())
      .post('/auth/password/change')
      .set('authorization', `Bearer ${login.body.accessToken}`)
      .send({
        currentPassword: 'not-the-password',
        newPassword: NEW_PASSWORD,
      })
      .expect(401);
    expect(res.body.code).toBe('invalid_credentials');
  });

  it('rejects re-using the bootstrap password as the new one', async () => {
    const login = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: bootstrap.password })
      .expect(200);

    const res = await request(app.getHttpServer())
      .post('/auth/password/change')
      .set('authorization', `Bearer ${login.body.accessToken}`)
      .send({
        currentPassword: bootstrap.password,
        newPassword: bootstrap.password,
      })
      .expect(400);
    expect(res.body.code).toBe('password_unchanged');
  });

  it('rejects a password shorter than 12 characters', async () => {
    const login = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: bootstrap.password })
      .expect(200);

    const res = await request(app.getHttpServer())
      .post('/auth/password/change')
      .set('authorization', `Bearer ${login.body.accessToken}`)
      .send({
        currentPassword: bootstrap.password,
        newPassword: 'short-pass',
      })
      .expect(400);
    expect(res.body.code).toBe('validation_failed');
    expect(res.body.fields.newPassword).toBeTruthy();
  });

  it('changes the password, returns a full session and revokes the old one', async () => {
    const first = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: bootstrap.password })
      .expect(200);
    // A second session, as if the operator had also signed in on another machine.
    const second = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: bootstrap.password })
      .expect(200);

    const changed = await request(app.getHttpServer())
      .post('/auth/password/change')
      .set('authorization', `Bearer ${first.body.accessToken}`)
      .send({ currentPassword: bootstrap.password, newPassword: NEW_PASSWORD })
      .expect(200);

    expect(changed.body.mustChangePassword).toBe(false);
    expect(changed.body.accessToken).toBeTruthy();
    // The returned session is a working one, not merely a flag flip.
    await request(app.getHttpServer())
      .get('/dashboards/me')
      .set('authorization', `Bearer ${changed.body.accessToken}`)
      .expect(200);

    // Every other refresh token for the account is dead: a stolen session must
    // not survive the rotation that was meant to remove it.
    const stale = await request(app.getHttpServer())
      .post('/auth/refresh')
      .send({ refreshToken: second.body.refreshToken });
    expect(stale.status).toBe(401);

    // The bootstrap password no longer authenticates.
    await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: bootstrap.password })
      .expect(401);

    // The chosen one does, with a full session.
    const fresh = await request(app.getHttpServer())
      .post('/auth/login')
      .send({ email: BOOTSTRAP_EMAIL, password: NEW_PASSWORD })
      .expect(200);
    expect(fresh.body.mustChangePassword).toBe(false);
    await request(app.getHttpServer())
      .get('/org-units')
      .set('authorization', `Bearer ${fresh.body.accessToken}`)
      .expect(200);
  });

  it('records when the credential was last chosen by its owner', async () => {
    const row = await db.query<{
      must_change_password: boolean;
      password_changed_at: string | null;
    }>(
      'SELECT must_change_password, password_changed_at FROM users WHERE lower(email) = lower($1)',
      [BOOTSTRAP_EMAIL],
    );
    expect(row.rows[0].must_change_password).toBe(false);
    expect(row.rows[0].password_changed_at).not.toBeNull();
  });

  it('will not overwrite an existing account, so a re-run cannot reset a live Admin', () => {
    // Exit code 2 is the script's "already exists" answer. This is the guard that
    // makes the script safe to leave in a runbook: running it twice on a
    // production database must not hand out a second password to a live account.
    let failed = false;
    try {
      execFileSync(
        'npx',
        [
          'tsx',
          'src/db/scripts/bootstrap-admin.ts',
          `--email=${BOOTSTRAP_EMAIL}`,
          `--name=${BOOTSTRAP_NAME}`,
        ],
        {
          cwd: API_ROOT,
          env: {
            ...process.env,
            DATABASE_URL: ADMIN_DATABASE_URL,
            BOOTSTRAP_OUTPUT: 'json',
          },
          encoding: 'utf8',
          stdio: 'pipe',
        },
      );
    } catch (err) {
      failed = true;
      const e = err as { status?: number; stderr?: string };
      expect(e.status).toBe(2);
      expect(e.stderr ?? '').toMatch(/already exists/i);
    }
    expect(failed).toBe(true);
  });
});

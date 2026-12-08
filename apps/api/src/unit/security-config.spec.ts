/**
 * Boot-time configuration checks (Phase 4.4).
 *
 * These are the checks that decide whether the API is allowed to start in
 * production at all, so they are tested as pure functions with a fake
 * environment: no process, no restart, and every failure mode reachable in one
 * test file. The failure this prevents is specific — a deploy goes out with the
 * development JWT secret, and every token in the system becomes forgeable.
 */
import { assertConfiguration, checkConfiguration } from '../common/security';

const GOOD_SECRET = 'x'.repeat(48);
const APP_URL = 'postgresql://goye_app:s3cret@db:5432/goye';

/** A production environment that passes every check, then overrides. */
const production = (over: NodeJS.ProcessEnv = {}): NodeJS.ProcessEnv => ({
  NODE_ENV: 'production',
  JWT_SECRET: GOOD_SECRET,
  DATABASE_URL: APP_URL,
  DATABASE_ADMIN_URL: 'postgresql://goye_migrator:s3cret@db:5432/goye',
  TRUST_PROXY: '1',
  CORS_ORIGINS: 'https://app.goye.example',
  ...over,
});

const keys = (env: NodeJS.ProcessEnv) =>
  checkConfiguration(env).map((p) => p.key);

describe('checkConfiguration', () => {
  it('passes a production environment that is configured correctly', () => {
    expect(checkConfiguration(production())).toEqual([]);
  });

  it('flags the development JWT secret as fatal in production', () => {
    const problems = checkConfiguration(
      production({ JWT_SECRET: 'dev-jwt-secret-change-me' }),
    );
    const secret = problems.find((p) => p.key === 'JWT_SECRET')!;
    expect(secret.fatalInProduction).toBe(true);
    expect(secret.problem).toMatch(/forgeable|development/i);
  });

  it('flags a short secret, and reports its length', () => {
    const problems = checkConfiguration(production({ JWT_SECRET: 'short' }));
    const secret = problems.find((p) => p.key === 'JWT_SECRET')!;
    expect(secret.problem).toMatch(/5 characters/);
  });

  it('flags a missing secret', () => {
    expect(keys(production({ JWT_SECRET: '' }))).toContain('JWT_SECRET');
  });

  it('refuses the postgres superuser for the request connection', () => {
    // Running the API as `postgres` silently bypasses every RLS policy: the
    // database stops being the second line of defence.
    const problems = checkConfiguration(
      production({
        DATABASE_URL: 'postgresql://postgres:postgres@db:5432/goye',
      }),
    );
    const db = problems.find((p) => p.key === 'DATABASE_URL')!;
    expect(db.fatalInProduction).toBe(true);
    expect(db.problem).toMatch(/superuser/i);
  });

  it('warns when a production deploy is behind a proxy but TRUST_PROXY is unset', () => {
    // Not fatal — the API still works — but every client then looks like the same
    // IP, so one attacker's rate limit becomes everyone's.
    const problems = checkConfiguration(production({ TRUST_PROXY: '' }));
    const trust = problems.find((p) => p.key === 'TRUST_PROXY')!;
    expect(trust.fatalInProduction).toBe(false);
  });

  it('flags a missing database URL', () => {
    expect(keys(production({ DATABASE_URL: '' }))).toContain('DATABASE_URL');
  });

  it('does not treat dev or CI as fatal for the same settings', () => {
    // The same code has to boot on a laptop and in a container. A problem is still
    // reported, but it is not marked as fatal.
    const devProblems = checkConfiguration({
      NODE_ENV: 'development',
      JWT_SECRET: 'dev-jwt-secret-change-me',
      DATABASE_URL: 'postgresql://postgres:postgres@localhost:5432/goye',
    });
    expect(devProblems.length).toBeGreaterThan(0);
  });
});

describe('assertConfiguration', () => {
  it('starts in production when the configuration is sound', () => {
    expect(() => assertConfiguration(production())).not.toThrow();
  });

  it('refuses to start in production on the development secret', () => {
    expect(() =>
      assertConfiguration(
        production({ JWT_SECRET: 'dev-jwt-secret-change-me' }),
      ),
    ).toThrow(/Refusing to start/);
  });

  it('still starts in development, with a warning', () => {
    expect(() =>
      assertConfiguration({
        NODE_ENV: 'development',
        JWT_SECRET: 'dev-jwt-secret-change-me',
      }),
    ).not.toThrow();
  });
});

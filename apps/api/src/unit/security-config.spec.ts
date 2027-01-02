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
  REDIS_URL: 'redis://redis:6379',
  JWT_SECRET: GOOD_SECRET,
  TOKEN_PEPPER: 'p'.repeat(48),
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

describe('TOKEN_PEPPER', () => {
  // D-66: the incident procedure says rotating the pepper ends every session. That
  // is only true if the pepper is secret. Before this check existed, a production
  // deploy could run on the pepper printed in the repository, and "rotating" it
  // during a breach would rotate to a value the attacker already had.

  it('fails the otherwise-correct production environment if it is missing', () => {
    const env = production();
    delete env.TOKEN_PEPPER;
    expect(keys(env)).toContain('TOKEN_PEPPER');
  });

  it('flags the development pepper as fatal in production', () => {
    const problem = checkConfiguration(
      production({ TOKEN_PEPPER: 'goye-dev-pepper' }),
    ).find((p) => p.key === 'TOKEN_PEPPER')!;
    expect(problem.fatalInProduction).toBe(true);
    // The message must say what an operator does about it, not just that it is bad.
    expect(problem.problem).toMatch(/recomputed from a dump/);
  });

  it('rejects a short pepper', () => {
    const problem = checkConfiguration(
      production({ TOKEN_PEPPER: 'too-short' }),
    ).find((p) => p.key === 'TOKEN_PEPPER')!;
    expect(problem.problem).toMatch(/at least 32 random bytes/);
  });

  it('rejects using the same value for both secrets', () => {
    // Not cosmetic: one shared value means neither key can be rotated alone, so
    // the incident runbook's "rotate the pepper" would also be "rotate the JWT
    // secret", and the operator would not know that.
    const shared = 's'.repeat(48);
    const problem = checkConfiguration(
      production({ JWT_SECRET: shared, TOKEN_PEPPER: shared }),
    ).find((p) => p.key === 'TOKEN_PEPPER')!;
    expect(problem.problem).toMatch(/one key must not serve two purposes/);
  });

  it('applies only to production, so a laptop still boots', () => {
    expect(
      keys({ NODE_ENV: 'development', JWT_SECRET: 'dev-jwt-secret-change-me' }),
    ).toContain('TOKEN_PEPPER');
    expect(() =>
      assertConfiguration({
        NODE_ENV: 'development',
        JWT_SECRET: 'dev-jwt-secret-change-me',
      }),
    ).not.toThrow();
  });
});

describe('assertConfiguration', () => {
  it('starts in production when the configuration is sound', () => {
    expect(() => assertConfiguration(production())).not.toThrow();
  });

  it('refuses to start in production on the development pepper', () => {
    expect(() =>
      assertConfiguration(production({ TOKEN_PEPPER: 'goye-dev-pepper' })),
    ).toThrow(/Refusing to start/);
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

describe('REDIS_URL for scheduled jobs', () => {
  it('is fatal in production when jobs are on and REDIS_URL is missing', () => {
    const env = production();
    delete env.REDIS_URL;
    const p = checkConfiguration(env).find((x) => x.key === 'REDIS_URL')!;
    expect(p.fatalInProduction).toBe(true);
  });

  it('is not required when jobs are switched off explicitly', () => {
    const env = production({ JOBS_ENABLED: 'false' });
    delete env.REDIS_URL;
    expect(checkConfiguration(env).map((x) => x.key)).not.toContain(
      'REDIS_URL',
    );
  });

  it('is not required outside production', () => {
    expect(
      checkConfiguration({
        NODE_ENV: 'development',
        JWT_SECRET: 'x'.repeat(40),
      }).map((x) => x.key),
    ).not.toContain('REDIS_URL');
  });
});

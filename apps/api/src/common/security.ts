import { Logger } from '@nestjs/common';

/**
 * Boot-time configuration checks (Phase 4.4).
 *
 * The failure mode this exists for: a deployment goes live with
 * `JWT_SECRET=dev-jwt-secret-change-me`, and every access token in the system is
 * forgeable by anyone who has read the source. A warning is not enough — nobody
 * reads boot logs on a Sunday morning — so in production this REFUSES to start.
 *
 * In dev and CI the same settings are allowed with a loud warning, because the
 * same code has to boot on a laptop and in a container.
 */
export interface ConfigProblem {
  key: string;
  problem: string;
  fatalInProduction: boolean;
}

const DEV_JWT_SECRET = 'dev-jwt-secret-change-me';

export function checkConfiguration(
  env: NodeJS.ProcessEnv = process.env,
): ConfigProblem[] {
  const problems: ConfigProblem[] = [];
  const secret = env.JWT_SECRET ?? '';

  if (!secret) {
    problems.push({
      key: 'JWT_SECRET',
      problem: 'is not set',
      fatalInProduction: true,
    });
  } else if (secret === DEV_JWT_SECRET) {
    problems.push({
      key: 'JWT_SECRET',
      problem: 'is the development default; every token is forgeable',
      fatalInProduction: true,
    });
  } else if (secret.length < 32) {
    problems.push({
      key: 'JWT_SECRET',
      problem: `is only ${secret.length} characters; use at least 32 random bytes`,
      fatalInProduction: true,
    });
  }

  // The API must never run as a superuser: it would silently bypass every RLS
  // policy in the database. Detected from the URL rather than a round trip so it
  // fails before the first request.
  const dbUrl = env.DATABASE_URL ?? '';
  if (/:\/\/postgres:/.test(dbUrl)) {
    problems.push({
      key: 'DATABASE_URL',
      problem:
        'connects as the `postgres` superuser; use the restricted app role so RLS applies',
      fatalInProduction: true,
    });
  }
  if (!dbUrl) {
    problems.push({
      key: 'DATABASE_URL',
      problem: 'is not set',
      fatalInProduction: true,
    });
  }

  if (!env.DATABASE_ADMIN_URL) {
    problems.push({
      key: 'DATABASE_ADMIN_URL',
      problem: 'is not set; logins will fail closed',
      // Dev boot is fine (the hierarchy suite always sets it); production is not,
      // because nobody can sign in.
      fatalInProduction: true,
    });
  }

  if (env.NODE_ENV === 'production' && !env.TRUST_PROXY) {
    problems.push({
      key: 'TRUST_PROXY',
      problem:
        'is not set; behind a proxy every client looks like the same IP, so rate limits and lockouts collapse into one bucket',
      fatalInProduction: false,
    });
  }

  if (env.NODE_ENV === 'production' && (env.CORS_ORIGINS ?? '') === '*') {
    problems.push({
      key: 'CORS_ORIGINS',
      problem: 'is "*" in production; name the web origins explicitly',
      fatalInProduction: false,
    });
  }

  return problems;
}

/**
 * Applies the checks. Fatal problems stop the process in production; elsewhere
 * they are logged once, per key, so the operator sees exactly what is wrong.
 */
export function assertConfiguration(
  env: NodeJS.ProcessEnv = process.env,
  logger: Logger = new Logger('Config'),
): void {
  const problems = checkConfiguration(env);
  if (problems.length === 0) return;
  const isProduction = env.NODE_ENV === 'production';
  for (const p of problems) {
    const message = `configuration: ${p.key} ${p.problem}`;
    if (isProduction && p.fatalInProduction) {
      logger.error(message);
    } else {
      logger.warn(message);
    }
  }
  const fatal = isProduction && problems.some((p) => p.fatalInProduction);
  if (fatal) {
    // Deliberately abrupt: a process that starts in this state will mint
    // forgeable tokens or bypass RLS, and no request should ever be served.
    throw new Error(
      'Refusing to start: production configuration is unsafe (see the errors above).',
    );
  }
}

/**
 * CORS origins for the web surface.
 *
 * Native clients (Android/iOS/Windows) send no Origin header, so they are
 * unaffected. `*` is allowed only outside production, where it is a dev
 * convenience; in production an explicit list is required, because
 * `origin: true` reflects any site into the browser's policy and lets a malicious
 * page call the API with a victim's credentials.
 */
export function corsOrigins(
  env: NodeJS.ProcessEnv = process.env,
): string[] | boolean {
  const raw = env.CORS_ORIGINS?.trim();
  if (!raw) {
    return env.NODE_ENV === 'production' ? [] : true;
  }
  if (raw === '*') {
    return env.NODE_ENV === 'production' ? [] : true;
  }
  return raw
    .split(',')
    .map((s) => s.trim())
    .filter(Boolean);
}

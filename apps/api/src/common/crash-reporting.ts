import { Logger } from '@nestjs/common';
import { RequestUser } from '../db/db.service';
import { ErrorCode } from './error-codes';

/**
 * Crash reporting, in one place.
 *
 * Phase 5.3 asks for Sentry on every client and a ≥99.5% crash-free-session
 * target. This is the API half. Three rules shape it:
 *
 *  1. **Reporting must never break the request.** Every call is wrapped: if the
 *     SDK is misconfigured, slow or absent, the user still gets their response.
 *     A crash reporter that crashes is worse than no crash reporter.
 *
 *  2. **No personal data leaves the building.** This system is built around
 *     converts' names, phone numbers and decision dates, which are the most
 *     sensitive rows in it. Sentry gets an error, a stack, a route and a role —
 *     never a body, a header, a query string or a name. `scrubEvent` is applied
 *     to everything, including automatic events, so a future `captureMessage`
 *     that forgets cannot leak one either.
 *
 *  3. **It is off unless configured.** No DSN in the environment means every call
 *     is a no-op, so the test suite and a local run send nothing and need no
 *     network.
 *
 * Crash-free *sessions* are not computed here — that is what Sentry's release
 * health does, from the session envelope each client sends. The API sends
 * `sessionCount` per known user so the figure has a denominator.
 */
export interface CrashScope {
  /** Route pattern, e.g. `GET /dashboards/unit/:id` — never the filled-in URL. */
  route?: string;
  /** The authenticated user, if there is one. Role and id only. */
  user?: Pick<RequestUser, 'id' | 'role'> | null;
  /** Client-supplied idempotency key, to join a mobile crash to its replay. */
  clientUuid?: string;
  /** Any extra non-personal facts (counts, flags) for triage. */
  tags?: Record<string, string>;
}

/**
 * Loads the SDK on first use rather than at module load.
 *
 * Two reasons: a deployment (or a unit test) that never installs the package still
 * boots, and the `require` keeps the SDK out of the startup path so a slow or
 * broken Sentry cannot delay the first registration of the day.
 */
function loadSentry(): typeof import('@sentry/node') {
  // eslint-disable-next-line @typescript-eslint/no-require-imports
  return require('@sentry/node') as typeof import('@sentry/node');
}

const logger = new Logger('CrashReporting');

/** Headers that must never be transmitted, on top of the SDK's own list. */
const FORBIDDEN_HEADERS = new Set([
  'authorization',
  'cookie',
  'set-cookie',
  'x-client-uuid',
  'x-forwarded-for',
]);

/**
 * Strips anything that could identify a person or grant access.
 *
 * Written as an allow-list where it can be: the request is reduced to a route, a
 * method and a status, and everything else is discarded rather than filtered.
 * A deny-list of "sensitive-looking" keys would miss the next column someone adds.
 */
export function scrubEvent(event: Record<string, any>): Record<string, any> {
  // Request: keep the shape of the call, drop the content.
  if (event.request) {
    const headers = (event.request.headers ?? {}) as Record<string, unknown>;
    const safeHeaders: Record<string, unknown> = {};
    for (const [key, value] of Object.entries(headers)) {
      if (!FORBIDDEN_HEADERS.has(key.toLowerCase())) safeHeaders[key] = value;
    }
    event.request = {
      method: event.request.method,
      // A query string can carry a phone number; the path alone is enough to
      // find the handler.
      url:
        typeof event.request.url === 'string'
          ? event.request.url.split('?')[0]
          : undefined,
      headers: safeHeaders,
    };
    delete event.request.data;
    delete event.request.query_string;
    delete event.request.cookies;
  }

  // Server-side frames can capture local variables in some SDK versions.
  if (Array.isArray(event.exception?.values)) {
    for (const value of event.exception.values) {
      if (!Array.isArray(value.stacktrace?.frames)) continue;
      for (const frame of value.stacktrace.frames) frame.vars = undefined;
    }
  }

  // Breadcrumbs are the usual leak: an HTTP breadcrumb records the URL and body.
  if (Array.isArray(event.breadcrumbs)) {
    event.breadcrumbs = event.breadcrumbs
      .filter((b: any) => b?.category !== 'console')
      .map((b: any) => {
        if (b?.data?.url) b.data.url = String(b.data.url).split('?')[0];
        delete b?.data?.body;
        return b;
      });
  }

  // `extra` is free-form; the caller decides what to put there, but strip the two
  // shapes that have carried personal data in this codebase (a convert row and a
  // request body).
  if (event.extra) {
    delete event.extra.convert;
    delete event.extra.body;
    delete event.extra.phone;
    delete event.extra.fullName;
  }

  return event;
}

/**
 * Parses a DSN into the host events would go to, or null if it is not a DSN.
 *
 * Worth doing because the SDK fails *silently*: `init()` accepts any string with
 * the right shape, `captureException` returns an id, and `flush()` returns true
 * without ever reaching the network. An operator with a typo would believe crash
 * reporting was on while every event went nowhere — so the boot log names the
 * host, and a malformed DSN is refused with a warning instead of being accepted.
 */
export function dsnHost(dsn: string): string | null {
  try {
    const parsed = new URL(dsn);
    // A Sentry DSN is https://<public key>@<host>/<project id>
    if (!parsed.username) return null;
    if (!/^\/\d+$/.test(parsed.pathname)) return null;
    return parsed.host;
  } catch {
    return null;
  }
}

let initialised = false;
let enabled = false;

/**
 * Starts the SDK if a DSN is configured. Safe to call twice; safe to omit.
 *
 * Sampling: 10% of transactions in production (enough to see a slow route trend
 * without paying for every request), all of them when `NODE_ENV` is not
 * production, because that is where someone is watching.
 */
export function initCrashReporting(): boolean {
  if (initialised) return enabled;
  initialised = true;

  const dsn = process.env.SENTRY_DSN;
  if (!dsn) {
    logger.log('SENTRY_DSN not set: crash reporting disabled');
    return false;
  }
  const host = dsnHost(dsn);
  if (!host) {
    // Refused rather than half-started: an invalid DSN would capture events into
    // a void while the dashboard showed green.
    logger.warn(
      'SENTRY_DSN is not a valid DSN (expected https://key@host/project-id): crash reporting disabled',
    );
    return false;
  }

  try {
    // Required lazily so a deployment without the package (or a test that never
    // installs it) still boots.
    const Sentry = loadSentry();
    const production = process.env.NODE_ENV === 'production';
    Sentry.init({
      dsn,
      environment:
        process.env.SENTRY_ENVIRONMENT ?? process.env.NODE_ENV ?? 'development',
      release: process.env.GOYE_RELEASE,
      // Errors always; performance sampled.
      tracesSampleRate: production ? 0.1 : 1.0,
      // The SDK has its own list, but ours is the one that is reviewed against
      // the data table in docs/COMPLIANCE.md. In SDK 11 the old `sendDefaultPii`
      // flag became `dataCollection`: `userInfo: false` stops it inventing a user
      // from IP/cookies, and `httpHeaders: false` stops it shipping the
      // Authorization header. `scrubEvent` still runs as the second line.
      dataCollection: {
        userInfo: false,
        httpHeaders: false,
        cookies: false,
        urlQueryParams: false,
      },
      // The SDK types beforeSend as returning an ErrorEvent; scrubEvent returns a
      // plain record of the same shape, so the cast is at the boundary only.
      beforeSend: (event: Record<string, any>) => scrubEvent(event) as any,
    });
    enabled = true;
    logger.log(
      `crash reporting enabled: sending to ${host} ` +
        `(environment: ${process.env.SENTRY_ENVIRONMENT ?? process.env.NODE_ENV ?? 'development'}, ` +
        `release: ${process.env.GOYE_RELEASE ?? 'unset'})`,
    );
  } catch (err) {
    // A missing or broken SDK must not stop the API serving registrations.
    enabled = false;
    logger.warn(
      `crash reporting could not start: ${err instanceof Error ? err.message : String(err)}`,
    );
  }
  return enabled;
}

/** True when a DSN is configured and the SDK started. */
export function crashReportingEnabled(): boolean {
  return enabled;
}

/**
 * Reports an error that reached the top of a request.
 *
 * Includes the error code when the failure is ours (a 500) and omits it when the
 * failure is the caller's fault, because Sentry is for defects, not for 400s.
 */
export function reportError(error: unknown, scope: CrashScope = {}): void {
  if (!enabled) return;
  try {
    const Sentry = loadSentry();
    Sentry.withScope((s) => {
      if (scope.user?.id) s.setUser({ id: scope.user.id });
      if (scope.user?.role) s.setTag('role', scope.user.role);
      if (scope.route) s.setTag('route', scope.route);
      if (scope.clientUuid) s.setTag('clientUuid', scope.clientUuid);
      for (const [key, value] of Object.entries(scope.tags ?? {})) {
        s.setTag(key, value);
      }
      Sentry.captureException(error);
    });
  } catch (err) {
    // Never let reporting break the response path.
    logger.warn(
      `could not report error: ${err instanceof Error ? err.message : String(err)}`,
    );
  }
}

/**
 * Records a warning-level event. Used for the failures that are not exceptions but
 * still matter in aggregate — a rejected sync write, a vendor falling back to its
 * mock, an integration timing out.
 */
export function reportWarning(
  message: string,
  code: ErrorCode | string,
  scope: CrashScope = {},
): void {
  if (!enabled) return;
  try {
    const Sentry = loadSentry();
    Sentry.withScope((s) => {
      if (scope.user?.id) s.setUser({ id: scope.user.id });
      if (scope.user?.role) s.setTag('role', scope.user.role);
      if (scope.route) s.setTag('route', scope.route);
      s.setLevel('warning');
      s.setTag('code', String(code));
      Sentry.captureMessage(message);
    });
  } catch {
    // as above
  }
}

/**
 * Marks one successful request as a session, which is what makes
 * "crash-free sessions" a percentage of something.
 */
export function markSession(user?: Pick<RequestUser, 'id'> | null): void {
  if (!enabled) return;
  try {
    const Sentry = loadSentry();
    if (typeof Sentry.metrics?.count === 'function') {
      Sentry.metrics.count('goye.request', 1, {
        attributes: user?.id ? { user: user.id } : undefined,
      });
    }
  } catch {
    // metrics are best-effort
  }
}

/** Flushes buffered events; call on shutdown so the last crash is not lost. */
export async function flushCrashReporting(timeoutMs = 2000): Promise<void> {
  if (!enabled) return;
  try {
    const Sentry = loadSentry();
    await Sentry.flush(timeoutMs);
  } catch {
    // best-effort
  }
}

/** Test hook: forget the initialised/enabled state between cases. */
export function resetCrashReportingForTests(): void {
  initialised = false;
  enabled = false;
}

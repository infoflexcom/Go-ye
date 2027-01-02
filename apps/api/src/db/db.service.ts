import {
  Injectable,
  Logger,
  OnModuleDestroy,
  OnModuleInit,
} from '@nestjs/common';
import { Pool, PoolClient, QueryResultRow } from 'pg';
import { AsyncLocalStorage } from 'node:async_hooks';

export interface RequestUser {
  id: string;
  role: string;
  orgUnitId: string | null;
  name?: string;
  phone?: string | null;
  email?: string | null;
}

/**
 * Single place that talks to Postgres.
 *
 * Two access paths, on purpose:
 *
 *  - `asUser` — AUTHPATH. Opens a transaction and issues
 *    `SET LOCAL app.user_id`, so Row-Level Security does the filtering. This is
 *    how every tenant-data request runs. `LOCAL` means the setting dies with the
 *    transaction, so a pooled connection cannot leak one user's identity into
 *    the next request.
 *
 *  - `asSystem` — pre-auth only. Runs as the schema owner (DATABASE_ADMIN_URL)
 *    because *before* anyone logs in there is no identity to scope by: password
 *    login has to read the users table to find out who is asking, and OTP
 *    issuance has to look up a phone number. Every call site is an authentication
 *    primitive that returns no domain data.
 *
 * If DATABASE_ADMIN_URL is unset, `asSystem` falls back to the normal pool and
 * fails closed (RLS denies) rather than silently escalating.
 */
@Injectable()
export class DbService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(DbService.name);
  private pool: Pool;
  private adminPool: Pool | null;
  /**
   * Per-call-chain flag, NOT an instance field.
   *
   * This started life as `private inTransaction = false`, which is wrong the
   * moment two requests overlap: request A opens a transaction and sets the flag,
   * then request B — on a *different pooled connection*, perfectly legally —
   * calls asUser() and is refused with "cannot be nested". A load test with 20
   * concurrent users turned every dashboard into a 500; the bug is invisible to
   * a sequential test suite, which is exactly why it survived to Phase 5.
   *
   * AsyncLocalStorage follows the async call chain, so the guard now means what
   * it was always meant to mean: *this* request must not nest its own asUser().
   */
  private readonly transactionScope = new AsyncLocalStorage<boolean>();

  constructor() {
    const connectionString =
      process.env.DATABASE_URL ??
      'postgresql://goye_app:goye_app@localhost:5432/goye';

    this.pool = new Pool({
      connectionString,
      max: Number(process.env.DB_POOL_MAX ?? 10),
      idleTimeoutMillis: 30_000,
      connectionTimeoutMillis: 10_000,
    });

    const adminUrl = process.env.DATABASE_ADMIN_URL;
    this.adminPool = adminUrl
      ? new Pool({
          connectionString: adminUrl,
          max: Number(process.env.DB_ADMIN_POOL_MAX ?? 2),
          idleTimeoutMillis: 30_000,
          connectionTimeoutMillis: 10_000,
        })
      : null;
  }

  async onModuleInit(): Promise<void> {
    // Fail loudly at boot rather than on the first request.
    const client = await this.pool.connect();
    try {
      await client.query('SELECT 1');
    } finally {
      client.release();
    }
    if (this.adminPool) {
      const admin = await this.adminPool.connect();
      try {
        await admin.query('SELECT 1');
      } finally {
        admin.release();
      }
    } else {
      this.logger.warn(
        'DATABASE_ADMIN_URL not set: login lookups will be subject to RLS and may fail.',
      );
    }
    this.logger.log(
      `database connection verified (privileged auth pool: ${this.adminPool ? 'available' : 'NOT configured'})`,
    );
  }

  async onModuleDestroy(): Promise<void> {
    await this.pool.end();
    await this.adminPool?.end();
  }

  /** Raw query on the request pool (RLS applies, no identity set). */
  async query<T extends QueryResultRow = QueryResultRow>(
    sql: string,
    params: unknown[] = [],
  ): Promise<T[]> {
    const res = await this.pool.query<T>(sql, params as never[]);
    return res.rows;
  }

  /**
   * Run `fn` in a transaction with the caller's identity set for RLS.
   *
   * Nesting is refused: a nested call takes a SECOND connection, so its
   * transaction cannot see the outer one's uncommitted rows (this produced a
   * 404 on "read back what I just created"). Use one statement with a CTE
   * instead of read-after-write inside a transaction.
   */
  async asUser<T>(
    userId: string | null,
    fn: (client: PoolClient) => Promise<T>,
  ): Promise<T> {
    if (this.transactionScope.getStore()) {
      throw new Error(
        'asUser() cannot be nested: split the work into separate queries or use a single CTE.',
      );
    }
    const client = await this.pool.connect();
    // `run` (not `enterWith`) so the flag is scoped to this callback's chain and
    // cannot leak into a sibling request that shares the same event-loop turn.
    return this.transactionScope.run(true, async () => {
      try {
        await client.query('BEGIN');
        await client.query('SELECT set_config($1, $2, true)', [
          'app.user_id',
          userId ?? '',
        ]);
        const result = await fn(client);
        await client.query('COMMIT');
        return result;
      } catch (err) {
        await client.query('ROLLBACK').catch(() => undefined);
        throw err;
      } finally {
        client.release();
      }
    });
  }

  /**
   * Pre-authentication lookups (find the user behind a phone/email).
   * Deliberately narrow and READ ONLY: no request handler may use this.
   */
  async asSystem<T>(fn: (client: PoolClient) => Promise<T>): Promise<T> {
    return this.runSystem(true, fn);
  }

  /**
   * Background job writes across users, as the system role. Used only by the
   * push dispatcher, which sets push_status on notifications. It is not for
   * request handlers: a request is scoped by asUser() and never reaches this.
   */
  async asJob<T>(fn: (client: PoolClient) => Promise<T>): Promise<T> {
    return this.runSystem(false, fn);
  }

  /**
   * Authentication writes only: issuing/revoking refresh tokens and consuming
   * OTP codes. These must happen before an identity exists, so they cannot run
   * under RLS; call sites touch `otp_codes` and `refresh_tokens` and nothing else.
   */
  async asSystemWrite<T>(fn: (client: PoolClient) => Promise<T>): Promise<T> {
    return this.runSystem(false, fn);
  }

  private async runSystem<T>(
    readOnly: boolean,
    fn: (client: PoolClient) => Promise<T>,
  ): Promise<T> {
    if (!this.adminPool) {
      throw new Error(
        'DATABASE_ADMIN_URL is not configured: authentication lookups are unavailable.',
      );
    }
    const client = await this.adminPool.connect();
    try {
      await client.query(readOnly ? 'BEGIN READ ONLY' : 'BEGIN');
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (err) {
      await client.query('ROLLBACK').catch(() => undefined);
      throw err;
    } finally {
      client.release();
    }
  }

  /** True when the privileged (owner) connection is configured; jobs need it. */
  hasAdminPool(): boolean {
    return this.adminPool !== null;
  }

  /** True when the schema is present (used by /health). */
  async schemaReady(): Promise<boolean> {
    try {
      const rows = await this.query<{ exists: boolean }>(
        "SELECT to_regclass('public.org_units') IS NOT NULL AS exists",
      );
      return rows[0]?.exists ?? false;
    } catch {
      return false;
    }
  }
}

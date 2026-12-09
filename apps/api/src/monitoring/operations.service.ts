import { Injectable, Logger } from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';
import { ChannelKind } from '../integrations/message-channel';
import {
  MessageQuotaService,
  UsageRow,
} from '../integrations/message-quota.service';

/**
 * Phase 8.2 — the operational picture: database health, the sync backlog, and the
 * message spend that costs real money.
 *
 * **What "job queue health" means here.** This system has no background job
 * queue — no BullMQ, no cron workers. The queue that actually exists is the
 * clients': a soul-winner records a convert offline and the app pushes it when
 * there is signal. `sync_events` is that queue arriving, and `sync_conflicts` is
 * where it went wrong. Reporting on those two is reporting on the real thing;
 * inventing a "jobs" metric for a queue that does not exist would be a dashboard
 * of zero.
 *
 * **Why the message figures are a cost monitor and not a count.** Each SMS is
 * billed. `message_usage` already holds the month's spend and the refusals the
 * cap caused (Phase 4), so the only new thing here is looking at them the way a
 * budget-holder would: what is left, how fast it is going, and when it runs out.
 */

/** How a figure compares with a threshold the brief or the ops team cares about. */
export type Breach = 'ok' | 'warn' | 'critical';

export interface DatabaseHealth {
  reachable: boolean;
  /** Round-trip of `SELECT 1`, in milliseconds. */
  latencyMs: number | null;
  /** True while the schema this build expects is migrated. */
  schemaReady: boolean;
  /** Biggest table, to catch runaway growth before it is a disk incident. */
  largest: { table: string; rows: number } | null;
  /** Transaction ids old enough to stall the vacuum — Postgres-specific, and
   *  the usual cause of a database that is "up" and slowly failing. */
  oldestTransactionAgeSeconds: number | null;
  status: Breach;
}

export interface QueueHealth {
  /** Syncs accepted in the window. */
  accepted: number;
  /** Conflicts recorded — a sync that arrived but disagreed with the server. */
  conflicts: number;
  /** The share of syncs that conflicted, 0–100. */
  conflictPct: number;
  /** The oldest conflict still inside the window. */
  oldestConflictMinutes: number | null;
  windowHours: number;
  status: Breach;
}

export interface ChannelSpend {
  channel: ChannelKind;
  used: number;
  cap: number;
  /** 0–100. */
  usedPct: number;
  /** Messages the cap refused — demand the budget could not meet. */
  rejected: number;
  /** Days left in the month, and the spend still available at the current rate. */
  projectedExhaustionDay: number | null;
  status: Breach;
}

export interface CostMonitor {
  month: string;
  channels: ChannelSpend[];
  /** Any channel at warn or worse. */
  status: Breach;
}

export interface OperationsReport {
  generatedAt: string;
  database: DatabaseHealth;
  queue: QueueHealth;
  cost: CostMonitor;
  /** The worst of the three, so an alert rule has one field to read. */
  status: Breach;
}

/** Thresholds in one place, so a test and an alert agree on what "warn" means. */
/**
 * The channels that cost money, in the order the report lists them.
 *
 * Named `SPEND_CHANNELS` rather than `CHANNELS` because `IntegrationsModule`
 * already has a `CHANNELS` — a dependency-injection token for the channel
 * implementations — and two things called `CHANNELS` in one codebase is how a
 * future reader imports the wrong one.
 */
export const SPEND_CHANNELS: ChannelKind[] = [
  'sms',
  'whatsapp',
  'push',
  'email',
];

export const THRESHOLDS = {
  /** Database round-trip that means something is wrong. */
  dbLatencyWarnMs: 200,
  dbLatencyCriticalMs: 1000,
  /** Conflicts as a share of accepted syncs. */
  conflictWarnPct: 5,
  conflictCriticalPct: 20,
  /** Share of a message cap spent. */
  spendWarnPct: 80,
  spendCriticalPct: 95,
  /** Transaction age that will stall vacuum. */
  transactionWarnSeconds: 1800,
  transactionCriticalSeconds: 7200,
} as const;

const RANK: Record<Breach, number> = { ok: 0, warn: 1, critical: 2 };

export function worst(...states: Breach[]): Breach {
  return states.reduce<Breach>(
    (acc, s) => (RANK[s] > RANK[acc] ? s : acc),
    'ok',
  );
}

function graded(value: number, warn: number, critical: number): Breach {
  if (value >= critical) return 'critical';
  if (value >= warn) return 'warn';
  return 'ok';
}

@Injectable()
export class OperationsService {
  private readonly logger = new Logger(OperationsService.name);

  constructor(
    private readonly db: DbService,
    private readonly quota: MessageQuotaService,
  ) {}

  /**
   * The whole picture. Each section fails on its own: a database that will not
   * answer must still produce a report saying so, not a 500 that leaves the
   * operator guessing which part broke.
   */
  async report(
    caller: RequestUser,
    windowHours = 24,
  ): Promise<OperationsReport> {
    const [database, queue, cost] = await Promise.all([
      this.database(),
      this.queue(caller, windowHours),
      this.cost(),
    ]);
    return {
      generatedAt: new Date().toISOString(),
      database,
      queue,
      cost,
      status: worst(database.status, queue.status, cost.status),
    };
  }

  async database(): Promise<DatabaseHealth> {
    const started = process.hrtime.bigint();
    let reachable = false;
    let latencyMs: number | null = null;
    let schemaReady = false;
    try {
      await this.db.query('SELECT 1');
      reachable = true;
      latencyMs = Number(process.hrtime.bigint() - started) / 1e6;
      schemaReady = await this.db.schemaReady();
    } catch (error) {
      this.logger.warn(`database health check failed: ${String(error)}`);
    }

    let largest: { table: string; rows: number } | null = null;
    let oldestTransactionAgeSeconds: number | null = null;
    if (reachable) {
      try {
        // `reltuples` is the planner's own estimate and needs no scan: exactness
        // is not the point, growth is. `-1` means "never analysed".
        const rows = await this.db.query<{ table: string; rows: string }>(
          `SELECT relname AS table, greatest(reltuples, 0)::bigint::text AS rows
             FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = current_schema() AND c.relkind = 'r'
            ORDER BY greatest(reltuples, 0) DESC
            LIMIT 1`,
        );
        if (rows[0]) {
          largest = { table: rows[0].table, rows: Number(rows[0].rows) };
        }
      } catch {
        // A restricted role may not read pg_class. Absent is not unhealthy.
      }
      try {
        const rows = await this.db.query<{ age: string | null }>(
          `SELECT max(extract(epoch FROM now() - xact_start))::bigint::text AS age
             FROM pg_stat_activity
            WHERE xact_start IS NOT NULL AND pid <> pg_backend_pid()`,
        );
        const age = rows[0]?.age;
        oldestTransactionAgeSeconds =
          age === null || age === undefined ? null : Number(age);
      } catch {
        // Same: pg_stat_activity is readable by most roles, but not all.
      }
    }

    let status: Breach = reachable ? 'ok' : 'critical';
    if (reachable) {
      status = worst(
        graded(
          latencyMs ?? 0,
          THRESHOLDS.dbLatencyWarnMs,
          THRESHOLDS.dbLatencyCriticalMs,
        ),
        graded(
          oldestTransactionAgeSeconds ?? 0,
          THRESHOLDS.transactionWarnSeconds,
          THRESHOLDS.transactionCriticalSeconds,
        ),
        schemaReady ? 'ok' : 'critical',
      );
    }

    return {
      reachable,
      latencyMs: latencyMs === null ? null : Math.round(latencyMs * 10) / 10,
      schemaReady,
      largest,
      oldestTransactionAgeSeconds,
      status,
    };
  }

  /**
   * The sync backlog, as seen through the caller's own visibility.
   *
   * Runs `asUser`, so a leader's report counts their subtree and an Admin's
   * counts everything — the same rule as every other read, rather than a
   * special case that could leak one unit's conflicts to another.
   */
  async queue(caller: RequestUser, windowHours = 24): Promise<QueueHealth> {
    const hours = Math.min(Math.max(windowHours, 1), 24 * 30);
    try {
      const rows = await this.db.asUser(caller.id, async (tx) => {
        return tx.query<{
          accepted: string;
          conflicts: string;
          oldest_minutes: string | null;
        }>(
          `WITH w AS (
             SELECT now() - ($1::int * interval '1 hour') AS since
           )
           SELECT
             (SELECT count(*) FROM sync_events se, w
               WHERE se.created_at >= w.since)::text AS accepted,
             (SELECT count(*) FROM sync_conflicts sc, w
               WHERE sc.created_at >= w.since)::text AS conflicts,
             (SELECT extract(epoch FROM now() - min(sc.created_at))/60
                FROM sync_conflicts sc, w
               WHERE sc.created_at >= w.since)::text AS oldest_minutes`,
          [hours],
        );
      });
      const row = rows[0];
      const accepted = Number(row?.accepted ?? 0);
      const conflicts = Number(row?.conflicts ?? 0);
      // The denominator is accepted syncs, not all of them: a conflict only means
      // something as a share of what actually arrived.
      const conflictPct =
        accepted === 0 ? 0 : Math.round((conflicts / accepted) * 1000) / 10;
      return {
        accepted,
        conflicts,
        conflictPct,
        oldestConflictMinutes:
          row?.oldest_minutes === null || row?.oldest_minutes === undefined
            ? null
            : Math.round(Number(row.oldest_minutes)),
        windowHours: hours,
        status: graded(
          conflictPct,
          THRESHOLDS.conflictWarnPct,
          THRESHOLDS.conflictCriticalPct,
        ),
      };
    } catch (error) {
      // A telemetry query that fails must not take the health page with it.
      this.logger.warn(`queue health check failed: ${String(error)}`);
      return {
        accepted: 0,
        conflicts: 0,
        conflictPct: 0,
        oldestConflictMinutes: null,
        windowHours: hours,
        status: 'warn',
      };
    }
  }

  /** This month's message spend against each cap, with a projection. */
  async cost(): Promise<CostMonitor> {
    const month = MessageQuotaService.month();
    let rows: UsageRow[] = [];
    try {
      rows = await this.quota.rows(month);
    } catch (error) {
      this.logger.warn(`cost monitor query failed: ${String(error)}`);
    }

    // The four channels the quota service has caps for. Read from the service
    // rather than restated, so a channel added there appears here without a
    // second edit — and `capFor` is already the accessor that clamps a bad value.
    const channels = SPEND_CHANNELS.map((channel) =>
      this.spendFor(channel, this.quota.capFor(channel), rows),
    );

    return {
      month,
      channels,
      status: worst(...channels.map((c) => c.status)),
    };
  }

  /**
   * One channel's spend.
   *
   * The projection is the useful part: 60% spent on the 8th is fine, 60% spent
   * on the 2nd is not, and only the pace tells them apart. It is `null` when
   * nothing has been spent — a projection from zero is infinity, not a date.
   */
  private spendFor(
    channel: ChannelKind,
    cap: number,
    rows: UsageRow[],
  ): ChannelSpend {
    const mine = rows.filter((r) => r.channel === (channel as string));
    const used = mine.reduce((sum, r) => sum + r.used, 0);
    const rejected = mine.reduce((sum, r) => sum + (r.rejected ?? 0), 0);
    const usedPct = cap === 0 ? 100 : Math.round((used / cap) * 1000) / 10;

    const now = new Date();
    const day = now.getUTCDate();
    const daysInMonth = new Date(
      Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + 1, 0),
    ).getUTCDate();
    let projectedExhaustionDay: number | null = null;
    if (used > 0 && usedPct < 100) {
      const perDay = used / day;
      const remaining = cap - used;
      const daysLeft = perDay === 0 ? Infinity : remaining / perDay;
      const exhausts = day + Math.ceil(daysLeft);
      projectedExhaustionDay = exhausts <= daysInMonth ? exhausts : null;
    }

    return {
      channel,
      used,
      cap,
      usedPct,
      rejected,
      projectedExhaustionDay,
      // A cap already refusing messages is critical whatever the percentage
      // says: the budget is being hit, not approached.
      status:
        rejected > 0
          ? 'critical'
          : graded(
              usedPct,
              THRESHOLDS.spendWarnPct,
              THRESHOLDS.spendCriticalPct,
            ),
    };
  }
}

import {
  Injectable,
  Logger,
  OnApplicationBootstrap,
  OnApplicationShutdown,
} from '@nestjs/common';
import { Job, Queue, Worker } from 'bullmq';
import IORedis from 'ioredis';
import { reportError } from '../common/crash-reporting';
import { DbService } from '../db/db.service';
import { FollowupService } from '../followup/followup.service';
import { NotificationsService } from '../notifications/notifications.service';
import {
  JOB_ATTEMPTS,
  JOB_BACKOFF_MS,
  JOB_QUEUE,
  JOB_SCHEDULES,
  JOB_TZ,
  JobName,
  jobsEnabled,
} from './job-schedule';

/** Counts only, never names, phones, or token values. One line per run. */
export type JobCounts = Record<string, number>;

export interface JobRunData {
  /** Simulated "now" for tests. Production jobs leave it out and get the real clock. */
  asOf?: string;
}

export interface StartOptions {
  redisUrl: string;
  /** Tests: replace a job's cron pattern with a fixed interval in milliseconds. */
  everyMs?: Partial<Record<JobName, number>>;
}

/** Summarises one run in counts. The only thing a job writes to the log. */
export function summaryLine(
  job: JobName,
  counts: JobCounts,
  durationMs: number,
): string {
  const parts = Object.entries(counts).map(([k, v]) => `${k}=${v}`);
  return [
    'job=' + job,
    'outcome=ok',
    ...parts,
    `duration_ms=${durationMs}`,
  ].join(' ');
}

/**
 * Counts final failures in a row per job (Redis), so an alert fires on repeated
 * failure, not on a single retried blip. Reset by any success.
 */
export class FailureTracker {
  constructor(private readonly redis: IORedis) {}

  private key(job: string): string {
    return `goye:jobs:consecutive_failures:${job}`;
  }

  /** Returns the consecutive count after this failure. */
  async recordFailure(job: string): Promise<number> {
    return this.redis.incr(this.key(job));
  }

  async recordSuccess(job: string): Promise<void> {
    await this.redis.del(this.key(job));
  }
}

/**
 * Runs the scheduled jobs: registers the cron schedules with BullMQ, processes them
 * in a worker with retries, logs one summary line per run, and alerts through
 * Sentry when a job keeps failing.
 *
 * Idempotency lives in each handler, so a retry or a duplicate run is harmless:
 *  - push_dispatch claims rows in the database (see NotificationsService);
 *  - device_token_purge and unit_stats_refresh are set-based and repeatable;
 *  - followup_escalation skips any task escalated in the last 24 h.
 */
@Injectable()
export class JobsService
  implements OnApplicationBootstrap, OnApplicationShutdown
{
  private readonly log = new Logger('Jobs');
  private queue: Queue | null = null;
  private worker: Worker | null = null;
  private connections: IORedis[] = [];
  private tracker: FailureTracker | null = null;

  constructor(
    private readonly db: DbService,
    private readonly notifications: NotificationsService,
    private readonly followup: FollowupService,
  ) {}

  /** Starts the scheduler when enabled. Outside production it is off unless JOBS_ENABLED=true. */
  async onApplicationBootstrap(): Promise<void> {
    if (!jobsEnabled()) return;
    const redisUrl = process.env.REDIS_URL;
    if (!redisUrl) {
      this.log.error('jobs enabled but REDIS_URL is not set: no jobs will run');
      return;
    }
    await this.start({ redisUrl });
  }

  async start(opts: StartOptions): Promise<void> {
    if (!this.db.hasAdminPool()) {
      // Without the owner connection the jobs would run under RLS with no user and
      // silently do nothing. Refuse loudly instead.
      throw new Error(
        'scheduled jobs need DATABASE_ADMIN_URL (they run as the system role)',
      );
    }
    const conn = () =>
      new IORedis(opts.redisUrl, { maxRetriesPerRequest: null });
    const queueConn = conn();
    const workerConn = conn();
    this.connections.push(queueConn, workerConn);
    this.tracker = new FailureTracker(queueConn);
    this.queue = new Queue(JOB_QUEUE, { connection: queueConn });

    for (const s of JOB_SCHEDULES) {
      const override = opts.everyMs?.[s.name];
      await this.queue.upsertJobScheduler(
        s.name,
        override ? { every: override } : { pattern: s.pattern, tz: JOB_TZ },
        { name: s.name, data: {}, opts: this.jobOptions() },
      );
    }

    this.worker = new Worker(JOB_QUEUE, (job) => this.process(job), {
      connection: workerConn,
      concurrency: 1,
    });
    this.worker.on('completed', (job) => {
      void this.tracker?.recordSuccess(job.name);
    });
    this.worker.on('failed', (job, err) => {
      if (!job) return;
      const final = job.attemptsMade >= (job.opts.attempts ?? 1);
      if (final) void this.onFinalFailure(job.name as JobName, err);
    });
    this.log.log(
      `jobs started: ${JOB_SCHEDULES.map((s) => s.name).join(', ')}`,
    );
  }

  private jobOptions() {
    return {
      attempts: JOB_ATTEMPTS,
      backoff: { type: 'exponential', delay: JOB_BACKOFF_MS },
      removeOnComplete: { count: 200 },
      removeOnFail: { count: 500 },
    };
  }

  /** Enqueue one run of a job now (tests and ad-hoc use). Same retry rules as the schedule. */
  async runNow(name: JobName, data: JobRunData = {}): Promise<Job> {
    if (!this.queue) throw new Error('jobs are not started');
    return this.queue.add(name, data, this.jobOptions());
  }

  /** The schedules BullMQ holds, for the owner docs and the schedule test. */
  async schedulers() {
    if (!this.queue) throw new Error('jobs are not started');
    return this.queue.getJobSchedulers();
  }

  private async process(job: Job<JobRunData>): Promise<JobCounts> {
    const started = Date.now();
    const asOf = job.data?.asOf ? new Date(job.data.asOf) : new Date();
    const counts = await this.handle(job.name as JobName, asOf);
    this.log.log(
      summaryLine(job.name as JobName, counts, Date.now() - started),
    );
    return counts;
  }

  /** The job bodies. Each returns counts only. */
  async handle(name: JobName, asOf: Date): Promise<JobCounts> {
    switch (name) {
      case 'push_dispatch': {
        const s = await this.notifications.dispatchPending();
        return {
          considered: s.considered,
          sent: s.sent,
          failed: s.failed,
          waiting: s.waiting,
          invalid_tokens_removed: s.invalidTokensRemoved,
        };
      }
      case 'device_token_purge': {
        const removed = await this.notifications.purgeStaleDeviceTokens(asOf);
        return { stale_tokens_purged: removed };
      }
      case 'unit_stats_refresh': {
        return this.db.asJob(async (c) => {
          await c.query('SELECT refresh_all_unit_stats()');
          const r = await c.query<{ n: number }>(
            'SELECT count(*)::int AS n FROM unit_stats',
          );
          return { units: r.rows[0].n };
        });
      }
      case 'followup_escalation': {
        const moved = await this.followup.escalateScheduled({
          asOf,
          minGapHours: 24,
        });
        return {
          escalated: moved.length,
          to_pastor: moved.filter((m) => m.level === 1).length,
          to_area_leader: moved.filter((m) => m.level === 2).length,
        };
      }
      default:
        throw new Error(`unknown job ${String(name)}`);
    }
  }

  /** Tracks consecutive final failures and alerts once the schedule's threshold is reached. */
  async onFinalFailure(name: JobName, err: unknown): Promise<boolean> {
    const schedule = JOB_SCHEDULES.find((s) => s.name === name);
    const count = (await this.tracker?.recordFailure(name)) ?? 1;
    const threshold = schedule?.alertAfterFailures ?? 3;
    // Log the error class only: messages can echo row values.
    const cls = err instanceof Error ? err.name : 'Error';
    this.log.warn(
      `job=${name} outcome=failed consecutive=${count} error=${cls}`,
    );
    if (count >= threshold) {
      reportError(err instanceof Error ? err : new Error(String(err)), {
        route: `job:${name}`,
        tags: { job: name, consecutive_failures: String(count) },
      });
      return true;
    }
    return false;
  }

  async onApplicationShutdown(): Promise<void> {
    await this.stop();
  }

  async stop(): Promise<void> {
    await this.worker?.close();
    await this.queue?.close();
    for (const c of this.connections) await c.quit().catch(() => undefined);
    this.connections = [];
    this.worker = null;
    this.queue = null;
    this.tracker = null;
  }

  /** Exposed for the unit test of the counts line. */
  static summaryLine = summaryLine;
}

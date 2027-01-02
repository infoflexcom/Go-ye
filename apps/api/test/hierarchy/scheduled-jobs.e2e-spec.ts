/**
 * SCHEDULED JOBS against real Postgres and real Redis (BullMQ).
 *
 * Nothing here calls an HTTP route. The jobs run from the queue, the way they run
 * in production. Proves:
 *   * the four schedules are registered with the right cron and timezone;
 *   * a scheduled job sends a push with no Admin request;
 *   * two concurrent dispatch runs, and two API instances, never send a row twice;
 *   * a run that throws is retried by the queue and the retry sends;
 *   * the daily jobs behave on a simulated clock and are idempotent;
 *   * overdue-task escalation climbs at most one step per 24 h, on a simulated clock;
 *   * a failure alert fires on the schedule's threshold of consecutive failures.
 */
import { INestApplication } from '@nestjs/common';
import { Client } from 'pg';
import IORedis from 'ioredis';
import { createApp } from '../../src/app.module.app';
import { JobsService } from '../../src/jobs/jobs.service';
import { JOB_SCHEDULES, JOB_TZ } from '../../src/jobs/job-schedule';
import { MessagingService } from '../../src/integrations/messaging.service';
import {
  ChannelKind,
  DeliveryResult,
  MessageChannel,
  OutboundMessage,
} from '../../src/integrations/message-channel';
import { NotificationsService } from '../../src/notifications/notifications.service';
import { DbService } from '../../src/db/db.service';
import { FollowupService } from '../../src/followup/followup.service';
import { buildFixture } from './fixture';
import { ADMIN_DATABASE_URL, Fixture } from './helpers';

jest.setTimeout(180_000);

const REDIS_URL = process.env.TEST_REDIS_URL ?? 'redis://localhost:6379/9';
const DAY = 86_400_000;

class FakePush implements MessageChannel {
  readonly kind: ChannelKind = 'push';
  readonly providerName = 'fcm';
  readonly sent: OutboundMessage[] = [];
  async send(message: OutboundMessage): Promise<DeliveryResult> {
    this.sent.push(message);
    return { accepted: true, providerId: 'p-' + this.sent.length };
  }
}

async function waitFor(
  cond: () => Promise<boolean>,
  timeoutMs = 30_000,
): Promise<void> {
  const until = Date.now() + timeoutMs;
  while (Date.now() < until) {
    if (await cond()) return;
    await new Promise((r) => setTimeout(r, 250));
  }
  throw new Error('timed out waiting for condition');
}

describe('Scheduled jobs (real Postgres + Redis)', () => {
  let app: INestApplication;
  let db: Client;
  let fixture: Fixture;
  let redis: IORedis;
  let jobs: JobsService;
  let notifications: NotificationsService;
  let messaging: MessagingService;
  let fake: FakePush;
  const started: JobsService[] = [];

  const swapPush = (channel: MessageChannel) =>
    (
      messaging as unknown as { channels: Map<ChannelKind, MessageChannel> }
    ).channels.set('push', channel);

  /** n pending notifications for one user, who has one registered device. */
  async function seedPending(n: number): Promise<string[]> {
    const ids: string[] = [];
    const user = fixture.users.soulWinner1.id;
    await db.query(
      `INSERT INTO device_tokens (user_id, token, platform) VALUES ($1, 'tok-main', 'android')
       ON CONFLICT DO NOTHING`,
      [user],
    );
    for (let i = 0; i < n; i++) {
      const r = await db.query<{ id: string }>(
        `INSERT INTO notifications (recipient_user_id, kind, body)
         VALUES ($1, 'followup_assigned', 'You have a new decision') RETURNING id`,
        [user],
      );
      ids.push(r.rows[0].id);
    }
    return ids;
  }

  async function statuses(ids: string[]): Promise<string[]> {
    const r = await db.query<{ push_status: string }>(
      'SELECT push_status FROM notifications WHERE id = ANY($1::uuid[])',
      [ids],
    );
    return r.rows.map((x) => x.push_status);
  }

  async function startJobs(
    svc: JobsService,
    everyMs?: Partial<Record<(typeof JOB_SCHEDULES)[number]['name'], number>>,
  ) {
    await svc.start({ redisUrl: REDIS_URL, everyMs });
    started.push(svc);
  }

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    fixture = await buildFixture(db);
    const created = await createApp();
    app = created.app;
    await app.init();
    jobs = app.get(JobsService);
    notifications = app.get(NotificationsService);
    messaging = app.get(MessagingService);
    redis = new IORedis(REDIS_URL, { maxRetriesPerRequest: null });
    await redis.flushdb();
  });

  afterAll(async () => {
    for (const s of started) await s.stop();
    await redis?.quit();
    await app?.close();
    await db?.end();
  });

  beforeEach(async () => {
    for (const s of started.splice(0)) await s.stop();
    await redis.flushdb();
    fake = new FakePush();
    swapPush(fake);
    await db.query('DELETE FROM device_tokens');
    await db.query('DELETE FROM notifications');
    await db.query("DELETE FROM message_usage WHERE channel = 'push'");
  });

  it('registers the four schedules with their cron pattern and timezone', async () => {
    await startJobs(jobs);
    const schedulers = await jobs.schedulers();
    const byId = new Map(schedulers.map((s) => [s.key, s]));
    for (const s of JOB_SCHEDULES) {
      const got = byId.get(s.name);
      expect(got).toBeDefined();
      expect(got?.pattern).toBe(s.pattern);
      expect(got?.tz).toBe(JOB_TZ);
    }
    // The audit purge is not scheduled: it stays a human-confirmed step.
    expect([...byId.keys()]).not.toContain('audit_purge');
    // The owner docs quote this schedule; print it so a reviewer can see it in the log.
    console.log(
      'SCHEDULE (' +
        JOB_TZ +
        ')\n' +
        JOB_SCHEDULES.map((s) => `  ${s.pattern.padEnd(12)} ${s.name}`).join(
          '\n',
        ),
    );
  });

  it('sends a pending push from the queue, with no Admin request', async () => {
    const ids = await seedPending(2);
    await startJobs(jobs, { push_dispatch: 1000 });
    await waitFor(async () => (await statuses(ids)).every((s) => s === 'sent'));
    expect(fake.sent).toHaveLength(2);
    expect(fake.sent[0].data?.notification_id).toBeDefined();
  });

  it('two API instances on one queue never send the same row twice', async () => {
    const ids = await seedPending(10);
    const second = new JobsService(
      app.get(DbService),
      notifications,
      app.get(FollowupService),
    );
    await startJobs(jobs, { push_dispatch: 500 });
    await startJobs(second, { push_dispatch: 500 });
    await waitFor(async () => (await statuses(ids)).every((s) => s === 'sent'));
    await new Promise((r) => setTimeout(r, 3_000)); // let later ticks run
    expect(fake.sent).toHaveLength(ids.length);
    const notified = new Set(
      fake.sent.map((m) => String(m.data?.notification_id)),
    );
    expect(notified.size).toBe(ids.length);
  });

  it('concurrent dispatch runs in one process do not double-send', async () => {
    const ids = await seedPending(20);
    const runs = await Promise.all([
      notifications.dispatchPending(),
      notifications.dispatchPending(),
      notifications.dispatchPending(),
      notifications.dispatchPending(),
    ]);
    expect(runs.reduce((n, r) => n + r.sent, 0)).toBe(ids.length);
    expect(fake.sent).toHaveLength(ids.length);
    expect(new Set(fake.sent.map((m) => m.data?.notification_id)).size).toBe(
      ids.length,
    );
  });

  it('a claim left by a crashed run is reclaimed only after the timeout', async () => {
    const ids = await seedPending(1);
    // Simulate a process that died after claiming: claimed 30 minutes ago.
    await db.query(
      `UPDATE notifications SET push_status = 'sending',
              push_claimed_at = now() - interval '30 minutes' WHERE id = $1`,
      [ids[0]],
    );
    const s = await notifications.dispatchPending();
    expect(s.sent).toBe(1);
    expect(await statuses(ids)).toEqual(['sent']);
  });

  it('a run that throws is retried by the queue, and the retry sends', async () => {
    const ids = await seedPending(1);
    const spy = jest
      .spyOn(notifications, 'dispatchPending')
      .mockRejectedValueOnce(new Error('simulated database blip'));
    await startJobs(jobs);
    const job = await jobs.runNow('push_dispatch');
    await waitFor(async () => (await job.getState()) === 'completed', 60_000);
    const calls = spy.mock.calls.length;
    spy.mockRestore();
    expect(calls).toBeGreaterThanOrEqual(2);
    expect(await statuses(ids)).toEqual(['sent']);
  });

  it('a throw mid-run releases the claimed rows so the next run sends them', async () => {
    const ids = await seedPending(3);
    const original = fake.send.bind(fake);
    let calls = 0;
    fake.send = async (m) => {
      calls++;
      if (calls === 2) throw new Error('transport crashed');
      return original(m);
    };
    await expect(notifications.dispatchPending()).rejects.toThrow(
      'transport crashed',
    );
    // Nothing is left claimed: no row is stuck in 'sending'.
    expect(await statuses(ids)).not.toContain('sending');
    const again = await notifications.dispatchPending();
    expect(again.sent).toBeGreaterThan(0);
    expect(await statuses(ids)).toEqual(['sent', 'sent', 'sent']);
  });

  it('daily device-token purge: simulated clock removes only rows past the window, once', async () => {
    const now = Date.now();
    await db.query(
      `INSERT INTO device_tokens (user_id, token, platform, last_seen)
       VALUES ($1, 'old-token', 'android', $2), ($1, 'fresh-token', 'android', $3)`,
      [
        fixture.users.soulWinner1.id,
        new Date(now - 70 * DAY),
        new Date(now - 10 * DAY),
      ],
    );
    expect(await jobs.handle('device_token_purge', new Date(now))).toEqual({
      stale_tokens_purged: 1,
    });
    // Same day again: nothing new to remove.
    expect(await jobs.handle('device_token_purge', new Date(now))).toEqual({
      stale_tokens_purged: 0,
    });
    // 55 days later the fresh token is past 60 days since last seen.
    expect(
      await jobs.handle('device_token_purge', new Date(now + 55 * DAY)),
    ).toEqual({ stale_tokens_purged: 1 });
    const left = await db.query('SELECT count(*)::int AS n FROM device_tokens');
    expect(left.rows[0].n).toBe(0);
  });

  it('daily unit-stats refresh covers every unit and is idempotent', async () => {
    const units = await db.query<{ n: number }>(
      'SELECT count(*)::int AS n FROM org_units',
    );
    const first = await jobs.handle('unit_stats_refresh', new Date());
    const second = await jobs.handle('unit_stats_refresh', new Date());
    expect(first).toEqual({ units: units.rows[0].n });
    expect(second).toEqual(first);
  });

  it('escalation on a simulated clock: one step per 24 h, never two in a day', async () => {
    const convert = await db.query<{ id: string; owner: string }>(
      'SELECT id, owner_org_unit_id AS owner FROM converts LIMIT 1',
    );
    const base = Date.now();
    const due = new Date(base - 2 * DAY);
    await db.query(
      `INSERT INTO followup_tasks (convert_id, assigned_user_id, kind, due_at, org_unit_id)
       VALUES ($1, $2, 'call', $3, $4)`,
      [
        convert.rows[0].id,
        fixture.users.soulWinner1.id,
        due,
        convert.rows[0].owner,
      ],
    );
    const level = async () =>
      (
        await db.query<{ escalation_level: number }>(
          'SELECT escalation_level FROM followup_tasks',
        )
      ).rows[0].escalation_level;

    const t1 = base;
    const first = await jobs.handle('followup_escalation', new Date(t1));
    expect(first).toMatchObject({ escalated: 1, to_pastor: 1 });
    expect(await level()).toBe(1);

    // Hourly runs inside the same day change nothing.
    for (let h = 1; h < 24; h++) {
      const r = await jobs.handle(
        'followup_escalation',
        new Date(t1 + h * 3_600_000),
      );
      expect(r.escalated).toBe(0);
    }
    expect(await level()).toBe(1);

    // The next day: one more step, to the area leader, and then it stops.
    const day2 = await jobs.handle(
      'followup_escalation',
      new Date(t1 + DAY + 60_000),
    );
    expect(day2).toMatchObject({ escalated: 1, to_area_leader: 1 });
    expect(await level()).toBe(2);
    const day3 = await jobs.handle(
      'followup_escalation',
      new Date(t1 + 2 * DAY),
    );
    expect(day3.escalated).toBe(0);
  });

  it('alerts only after the schedule threshold of consecutive failures, and a success resets it', async () => {
    await startJobs(jobs);
    const err = new Error('boom');
    // device_token_purge alerts after 2 consecutive failures.
    expect(await jobs.onFinalFailure('device_token_purge', err)).toBe(false);
    expect(await jobs.onFinalFailure('device_token_purge', err)).toBe(true);
    // A successful run of the same job resets its count (the count is per job).
    const ok = await jobs.runNow('device_token_purge');
    await waitFor(async () => (await ok.getState()) === 'completed');
    await new Promise((r) => setTimeout(r, 300));
    expect(await jobs.onFinalFailure('device_token_purge', err)).toBe(false);
  });
});

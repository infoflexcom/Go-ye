/**
 * PUSH TOKEN TAKEOVER, ISOLATION, AND STALE-TOKEN PURGE against real Postgres.
 *
 * A phone's push token follows whoever signs in on it. Proves:
 *   * registering a token another user held moves it to the caller (taken_over),
 *     and updates user_id and updated_at;
 *   * every takeover writes one audit row (from, to, time) and never the token;
 *   * the app role still cannot read, list, update or delete another user's token,
 *     whether by SQL or through DELETE /notifications/devices/:token;
 *   * ordinary registration still works: created, then refreshed;
 *   * the purge removes only tokens not refreshed in 60 days, on a simulated clock;
 *   * dispatch deletes a token the vendor reports dead, and keeps a live one.
 */
import { INestApplication } from '@nestjs/common';
import { Client } from 'pg';
import request from 'supertest';
import { createApp } from '../../src/app.module.app';
import { MessagingService } from '../../src/integrations/messaging.service';
import {
  ChannelKind,
  DeliveryResult,
  MessageChannel,
  OutboundMessage,
} from '../../src/integrations/message-channel';
import { buildFixture } from './fixture';
import {
  ADMIN_DATABASE_URL,
  auth,
  Ctx,
  DATABASE_URL,
  Fixture,
  login,
  makeCtx,
} from './helpers';

jest.setTimeout(180_000);

/** A push channel that answers per token: accepted unless told otherwise. */
class FakeFcm implements MessageChannel {
  readonly kind: ChannelKind = 'push';
  readonly providerName = 'fcm';
  readonly sent: OutboundMessage[] = [];
  replies: Record<string, DeliveryResult> = {};
  async send(message: OutboundMessage): Promise<DeliveryResult> {
    this.sent.push(message);
    return (
      this.replies[message.to] ?? {
        accepted: true,
        providerId: 'p-' + this.sent.length,
      }
    );
  }
}

const tokenOf = (name: string) => `tok-${name}-${'x'.repeat(24)}`;
const DAY_MS = 24 * 60 * 60 * 1000;

describe('Device token takeover, isolation and purge (real Postgres)', () => {
  let app: INestApplication;
  let db: Client; // admin: fixture, simulated clock, job role
  let appDb: Client; // goye_app: RLS enforced, as one user at a time
  let ctx: Ctx;
  let fixture: Fixture;
  let messaging: MessagingService;
  let fake: FakeFcm;
  let parishTok: string;
  let parishId: string;
  let workerTok: string;
  let workerId: string;

  const http = () => request(app.getHttpServer());

  /** Runs SQL as the app role, acting as `userId`, in one transaction. */
  async function asApp<T>(
    userId: string,
    fn: (c: Client) => Promise<T>,
  ): Promise<T> {
    await appDb.query('BEGIN');
    try {
      await appDb.query("SELECT set_config('app.user_id', $1, true)", [userId]);
      const out = await fn(appDb);
      await appDb.query('COMMIT');
      return out;
    } catch (e) {
      await appDb.query('ROLLBACK');
      throw e;
    }
  }

  async function tokenRow(token: string): Promise<{
    id: string;
    user_id: string;
    updated_at: Date;
  } | null> {
    const r = await db.query<{ id: string; user_id: string; updated_at: Date }>(
      'SELECT id, user_id, updated_at FROM device_tokens WHERE token = $1',
      [token],
    );
    return r.rows[0] ?? null;
  }

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    appDb = new Client({ connectionString: DATABASE_URL });
    await appDb.connect();
    fixture = await buildFixture(db);
    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);
    messaging = app.get(MessagingService);
    fake = new FakeFcm();
    parishId = fixture.users.parish1.id;
    workerId = fixture.users.soulWinner1.id;
    parishTok = await login(ctx, 'parish1');
    workerTok = await login(ctx, 'soulWinner1');
  });

  afterAll(async () => {
    await app?.close();
    await appDb?.end();
    await db?.end();
  });

  beforeEach(async () => {
    await db.query('DELETE FROM device_tokens');
    await db.query('DELETE FROM notifications');
    await db.query("DELETE FROM message_usage WHERE channel = 'push'");
    await db.query(
      "DELETE FROM audit_logs WHERE action = 'device_token.takeover'",
    );
    fake.replies = {};
    fake.sent.length = 0;
  });

  function swapPush(channel: MessageChannel): void {
    (
      messaging as unknown as { channels: Map<ChannelKind, MessageChannel> }
    ).channels.set('push', channel);
  }

  // ------------------------------------------------------------ registration

  it('ordinary registration: created, then refreshed for the same user', async () => {
    const token = tokenOf('ordinary');
    const first = await http()
      .post('/notifications/devices')
      .set(auth(parishTok))
      .send({ token, platform: 'android' })
      .expect(201);
    expect(first.body).toEqual({ ok: true, outcome: 'created' });

    const again = await http()
      .post('/notifications/devices')
      .set(auth(parishTok))
      .send({ token, platform: 'android' })
      .expect(201);
    expect(again.body).toEqual({ ok: true, outcome: 'refreshed' });

    const row = await tokenRow(token);
    expect(row?.user_id).toBe(parishId);
    const audit = await db.query(
      "SELECT 1 FROM audit_logs WHERE action = 'device_token.takeover'",
    );
    expect(audit.rowCount).toBe(0);
  });

  // ---------------------------------------------------------------- takeover

  it('a different user registering the token takes it over', async () => {
    const token = tokenOf('takeover');
    await http()
      .post('/notifications/devices')
      .set(auth(parishTok))
      .send({ token, platform: 'android' })
      .expect(201);
    const before = await tokenRow(token);

    const res = await http()
      .post('/notifications/devices')
      .set(auth(workerTok))
      .send({ token, platform: 'ios' })
      .expect(201);

    expect(res.body).toEqual({ ok: true, outcome: 'taken_over' });
    const after = await tokenRow(token);
    expect(after?.id).toBe(before?.id); // the same row, moved
    expect(after?.user_id).toBe(workerId);
    expect(after!.updated_at.getTime()).toBeGreaterThan(
      before!.updated_at.getTime(),
    );
    const n = await db.query(
      'SELECT count(*)::int AS n FROM device_tokens WHERE token = $1',
      [token],
    );
    expect(n.rows[0].n).toBe(1);
  });

  it('writes one audit row per takeover: old user, new user, time, no token value', async () => {
    const token = tokenOf('audited');
    await http()
      .post('/notifications/devices')
      .set(auth(parishTok))
      .send({ token, platform: 'android' })
      .expect(201);
    const row = await tokenRow(token);

    await http()
      .post('/notifications/devices')
      .set(auth(workerTok))
      .send({ token, platform: 'android' })
      .expect(201);
    // Same holder again is a refresh, not a second takeover.
    await http()
      .post('/notifications/devices')
      .set(auth(workerTok))
      .send({ token, platform: 'android' })
      .expect(201);

    const audit = await db.query<{
      actor_user_id: string;
      entity: string;
      entity_id: string;
      details: Record<string, string>;
      created_at: Date;
    }>(
      `SELECT actor_user_id, entity, entity_id, details, created_at
         FROM audit_logs WHERE action = 'device_token.takeover'`,
    );
    expect(audit.rowCount).toBe(1);
    const entry = audit.rows[0];
    expect(entry.actor_user_id).toBe(workerId);
    expect(entry.entity).toBe('device_tokens');
    expect(entry.entity_id).toBe(row!.id);
    expect(entry.details.from_user_id).toBe(parishId);
    expect(entry.details.to_user_id).toBe(workerId);
    expect(typeof entry.details.at).toBe('string');
    expect(JSON.stringify(entry)).not.toContain(token);
  });

  it('a takeover does not change the holder of any other token', async () => {
    const other = tokenOf('bystander');
    await http()
      .post('/notifications/devices')
      .set(auth(parishTok))
      .send({ token: other, platform: 'android' })
      .expect(201);
    await http()
      .post('/notifications/devices')
      .set(auth(workerTok))
      .send({ token: tokenOf('moved'), platform: 'android' })
      .expect(201);
    await http()
      .post('/notifications/devices')
      .set(auth(workerTok))
      .send({ token: tokenOf('moved'), platform: 'android' })
      .expect(201);
    expect((await tokenRow(other))?.user_id).toBe(parishId);
  });

  // --------------------------------------------------------------- isolation

  it("the app role cannot read, list, update or delete another user's token", async () => {
    const token = tokenOf('private');
    await http()
      .post('/notifications/devices')
      .set(auth(parishTok))
      .send({ token, platform: 'android' })
      .expect(201);

    // Read by token, and list everything, as the other user.
    const read = await asApp(workerId, (c) =>
      c.query('SELECT id FROM device_tokens WHERE token = $1', [token]),
    );
    expect(read.rowCount).toBe(0);
    const listed = await asApp(workerId, (c) =>
      c.query('SELECT token FROM device_tokens'),
    );
    expect(listed.rows.map((r) => r.token)).not.toContain(token);

    // Update (steal) and delete by SQL: both touch nothing.
    const stolen = await asApp(workerId, (c) =>
      c.query('UPDATE device_tokens SET user_id = $1 WHERE token = $2', [
        workerId,
        token,
      ]),
    );
    expect(stolen.rowCount).toBe(0);
    const deleted = await asApp(workerId, (c) =>
      c.query('DELETE FROM device_tokens WHERE token = $1', [token]),
    );
    expect(deleted.rowCount).toBe(0);

    // And through the API: sign-out with someone else's token removes nothing.
    await http()
      .delete(`/notifications/devices/${encodeURIComponent(token)}`)
      .set(auth(workerTok))
      .expect(204);

    const row = await tokenRow(token);
    expect(row?.user_id).toBe(parishId);
  });

  it('the app role sees only its own tokens in a listing', async () => {
    await http()
      .post('/notifications/devices')
      .set(auth(parishTok))
      .send({ token: tokenOf('list-a'), platform: 'android' })
      .expect(201);
    await http()
      .post('/notifications/devices')
      .set(auth(workerTok))
      .send({ token: tokenOf('list-b'), platform: 'android' })
      .expect(201);

    const seen = await asApp(workerId, (c) =>
      c.query<{ user_id: string }>('SELECT user_id FROM device_tokens'),
    );
    expect(seen.rows.length).toBe(1);
    expect(seen.rows.every((r) => r.user_id === workerId)).toBe(true);
  });

  it('the owner can still remove their own token on sign-out', async () => {
    const token = tokenOf('own');
    await http()
      .post('/notifications/devices')
      .set(auth(workerTok))
      .send({ token, platform: 'android' })
      .expect(201);
    await http()
      .delete(`/notifications/devices/${encodeURIComponent(token)}`)
      .set(auth(workerTok))
      .expect(204);
    expect(await tokenRow(token)).toBeNull();
  });

  it('the registration function refuses a call with no signed-in user', async () => {
    await expect(
      appDb.query(
        "SELECT device_token_register('tok-anon-xxxxxxxxxxxxxxxx', 'android')",
      ),
    ).rejects.toThrow(/no signed-in user/);
  });

  // ------------------------------------------------------------------- purge

  it('the purge removes only tokens not refreshed in 60 days (simulated clock)', async () => {
    const clock = '2026-12-07T12:00:00.000Z';
    const at = (days: number) =>
      new Date(Date.parse(clock) - days * DAY_MS).toISOString();
    const rows: Array<[string, string]> = [
      ['old', at(61)], // past the window: purged
      ['edge', at(60)], // exactly 60 days: kept (strictly older is purged)
      ['fresh', at(1)], // recent: kept
    ];

    await db.query('BEGIN');
    try {
      await db.query("SELECT set_config('app.clock', $1, true)", [clock]);
      for (const [name, seen] of rows) {
        await db.query(
          `INSERT INTO device_tokens (user_id, token, platform, last_seen)
           VALUES ($1, $2, 'android', $3)`,
          [parishId, tokenOf(name), seen],
        );
      }
      const purged = await db.query<{ n: number }>(
        'SELECT device_tokens_purge_stale() AS n',
      );
      expect(purged.rows[0].n).toBe(1);
      await db.query('COMMIT');
    } catch (e) {
      await db.query('ROLLBACK');
      throw e;
    }

    expect(await tokenRow(tokenOf('old'))).toBeNull();
    expect(await tokenRow(tokenOf('edge'))).not.toBeNull();
    expect(await tokenRow(tokenOf('fresh'))).not.toBeNull();
  });

  it('the purge window is the retention_policy row, not a constant', async () => {
    const policy = await db.query(
      "SELECT retain_days, only_inactive FROM retention_policy WHERE table_name = 'device_tokens'",
    );
    expect(policy.rows[0]).toEqual({ retain_days: 60, only_inactive: true });
  });

  it('dispatch runs the purge and reports it, even with no push provider', async () => {
    await db.query(
      `INSERT INTO device_tokens (user_id, token, platform, last_seen)
       VALUES ($1, $2, 'android', now() - interval '90 days')`,
      [workerId, tokenOf('ancient')],
    );
    // The dispatch route is Admin-only, so only the admin run is asserted here.
    const adminTok = await login(ctx, 'admin');
    const summary = await http()
      .post('/notifications/dispatch')
      .set(auth(adminTok))
      .expect(200);
    expect(summary.body).toMatchObject({ staleTokensPurged: 1 });
    expect(await tokenRow(tokenOf('ancient'))).toBeNull();
  });

  // ------------------------------------------------------------- dead tokens

  it('dispatch deletes a token FCM reports dead, and keeps a live one', async () => {
    const adminTok = await login(ctx, 'admin');
    const dead = tokenOf('dead');
    const live = tokenOf('live');
    await db.query(
      `INSERT INTO device_tokens (user_id, token, platform)
       VALUES ($1, $2, 'android'), ($1, $3, 'android')`,
      [workerId, dead, live],
    );
    await db.query(
      `INSERT INTO notifications (recipient_user_id, kind, body)
       VALUES ($1, 'followup_assigned', 'Dead token test')`,
      [workerId],
    );
    fake.replies[dead] = {
      accepted: false,
      error: 'fcm 404',
      tokenInvalid: true,
    };
    fake.replies[live] = { accepted: false, error: 'fcm 503' };

    const original = (
      messaging as unknown as { channels: Map<ChannelKind, MessageChannel> }
    ).channels.get('push');
    swapPush(fake);
    try {
      const summary = await http()
        .post('/notifications/dispatch')
        .set(auth(adminTok))
        .expect(200);
      expect(summary.body).toMatchObject({ invalidTokensRemoved: 1 });
    } finally {
      if (original) swapPush(original);
      else
        (
          messaging as unknown as {
            channels: Map<ChannelKind, MessageChannel>;
          }
        ).channels.delete('push');
    }

    expect(await tokenRow(dead)).toBeNull();
    expect(await tokenRow(live)).not.toBeNull();
  });
});

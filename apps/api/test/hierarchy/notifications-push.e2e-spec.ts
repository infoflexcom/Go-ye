/**
 * PUSH WITH IN-APP FALLBACK against real Postgres.
 *
 * Reassignment writes an in-app notification (always). The dispatcher then sends a
 * push to each of the recipient's registered devices (device_tokens), through the
 * one messaging door (quota applies). Proves:
 *   * with no real push provider (the mock), nothing is sent and nothing is marked
 *     sent: the in-app row stays, push_status stays pending;
 *   * with a real provider and a registered device, the push goes out and the row
 *     is marked sent, with the notification id in the data payload;
 *   * a vendor refusal counts an attempt, and after PUSH_MAX_ATTEMPTS the row is
 *     failed, not retried forever;
 *   * a recipient with no device stays pending (it goes out when they register);
 *   * the monthly push cap leaves the row pending without spending an attempt;
 *   * the dispatch route is Admin-only;
 *   * a user reads only their own notifications.
 */
import { INestApplication } from '@nestjs/common';
import { Client } from 'pg';
import request from 'supertest';
import { createApp } from '../../src/app.module.app';
import { MessagingService } from '../../src/integrations/messaging.service';
import { MessageQuotaService } from '../../src/integrations/message-quota.service';
import {
  ChannelKind,
  DeliveryResult,
  MessageChannel,
  OutboundMessage,
} from '../../src/integrations/message-channel';
import { PUSH_MAX_ATTEMPTS } from '../../src/notifications/notifications.service';
import { buildFixture } from './fixture';
import {
  ADMIN_DATABASE_URL,
  auth,
  Ctx,
  Fixture,
  login,
  makeCtx,
} from './helpers';

jest.setTimeout(180_000);

class FakeFcm implements MessageChannel {
  readonly kind: ChannelKind = 'push';
  readonly providerName = 'fcm';
  readonly sent: OutboundMessage[] = [];
  accept = true;
  async send(message: OutboundMessage): Promise<DeliveryResult> {
    this.sent.push(message);
    return this.accept
      ? { accepted: true, providerId: 'p-' + this.sent.length }
      : { accepted: false, error: 'UNREGISTERED' };
  }
}

describe('Push with in-app fallback (real Postgres)', () => {
  let app: INestApplication;
  let db: Client;
  let fixture: Fixture;
  let ctx: Ctx;
  let messaging: MessagingService;
  let quota: MessageQuotaService;
  let fake: FakeFcm;
  let adminTok: string;
  let workerTok: string;
  let workerId: string;
  let parishTok: string;

  const http = () => request(app.getHttpServer());

  async function seedNotification(
    userId: string,
    body: string,
  ): Promise<string> {
    const r = await db.query<{ id: string }>(
      `INSERT INTO notifications (recipient_user_id, kind, body)
       VALUES ($1, 'followup_assigned', $2) RETURNING id`,
      [userId, body],
    );
    return r.rows[0].id;
  }

  async function pushStatus(
    id: string,
  ): Promise<{ push_status: string; push_attempts: number }> {
    const r = await db.query(
      'SELECT push_status, push_attempts FROM notifications WHERE id = $1',
      [id],
    );
    return r.rows[0];
  }

  async function registerDevice(userId: string, token: string): Promise<void> {
    await db.query(
      `INSERT INTO device_tokens (user_id, token, platform) VALUES ($1, $2, 'android')`,
      [userId, token],
    );
  }

  beforeAll(async () => {
    db = new Client({ connectionString: ADMIN_DATABASE_URL });
    await db.connect();
    fixture = await buildFixture(db);
    const created = await createApp();
    app = created.app;
    await app.init();
    ctx = makeCtx(app, db, fixture);
    messaging = app.get(MessagingService);
    quota = app.get(MessageQuotaService);
    fake = new FakeFcm();
    adminTok = await login(ctx, 'admin');
    workerId = fixture.users.soulWinner1.id;
    workerTok = await login(ctx, 'soulWinner1');
    parishTok = await login(ctx, 'parish1');
  });

  afterAll(async () => {
    await app?.close();
    await db?.end();
  });

  beforeEach(async () => {
    await db.query('DELETE FROM device_tokens');
    await db.query('DELETE FROM notifications');
    await db.query("DELETE FROM message_usage WHERE channel = 'push'");
  });

  it('with no real push provider, nothing is sent and the row stays pending', async () => {
    const id = await seedNotification(workerId, 'You have a new decision');
    await registerDevice(workerId, 'tok-mock');
    // The app boots with the mock push channel (no FCM credentials in CI).
    const summary = await http()
      .post('/notifications/dispatch')
      .set(auth(adminTok))
      .expect(200);
    expect(summary.body).toMatchObject({ configured: false, sent: 0 });
    expect(await pushStatus(id)).toEqual({
      push_status: 'pending',
      push_attempts: 0,
    });
  });

  it('with a real provider and a device, sends the push and marks the row sent', async () => {
    const id = await seedNotification(workerId, 'You have a new decision');
    await registerDevice(workerId, 'tok-1');
    swapPush(fake);
    const summary = await http()
      .post('/notifications/dispatch')
      .set(auth(adminTok))
      .expect(200);
    expect(summary.body).toMatchObject({ configured: true, sent: 1 });
    expect(fake.sent).toHaveLength(1);
    expect(fake.sent[0]).toMatchObject({
      to: 'tok-1',
      kind: 'assignment',
      body: 'You have a new decision',
    });
    expect(fake.sent[0].data).toMatchObject({ notification_id: id });
    expect(await pushStatus(id)).toEqual({
      push_status: 'sent',
      push_attempts: 1,
    });
  });

  it('a vendor refusal counts an attempt; after the cap the row is failed', async () => {
    const id = await seedNotification(workerId, 'Refused');
    await registerDevice(workerId, 'tok-bad');
    swapPush(fake);
    fake.accept = false;
    for (let i = 1; i < PUSH_MAX_ATTEMPTS; i++) {
      await http()
        .post('/notifications/dispatch')
        .set(auth(adminTok))
        .expect(200);
      expect(await pushStatus(id)).toEqual({
        push_status: 'pending',
        push_attempts: i,
      });
    }
    const last = await http()
      .post('/notifications/dispatch')
      .set(auth(adminTok))
      .expect(200);
    expect(last.body).toMatchObject({ failed: 1 });
    expect(await pushStatus(id)).toEqual({
      push_status: 'failed',
      push_attempts: PUSH_MAX_ATTEMPTS,
    });
    fake.accept = true;
  });

  it('a recipient with no device stays pending until they register one', async () => {
    const id = await seedNotification(workerId, 'No device yet');
    swapPush(fake);
    await http()
      .post('/notifications/dispatch')
      .set(auth(adminTok))
      .expect(200);
    expect(await pushStatus(id)).toEqual({
      push_status: 'pending',
      push_attempts: 0,
    });
    await registerDevice(workerId, 'tok-late');
    await http()
      .post('/notifications/dispatch')
      .set(auth(adminTok))
      .expect(200);
    expect(await pushStatus(id)).toEqual({
      push_status: 'sent',
      push_attempts: 1,
    });
  });

  it('the monthly push cap leaves the row pending without spending an attempt', async () => {
    const id = await seedNotification(workerId, 'Over cap');
    await registerDevice(workerId, 'tok-cap');
    swapPush(fake);
    // The cap is captured at boot; set the push entry to 0 on the live service and restore it.
    const caps = (quota as unknown as { caps: Record<string, number> }).caps;
    const prev = caps.push;
    caps.push = 0;
    try {
      const s = await http()
        .post('/notifications/dispatch')
        .set(auth(adminTok))
        .expect(200);
      expect(s.body).toMatchObject({ sent: 0, waiting: 1 });
      expect(await pushStatus(id)).toEqual({
        push_status: 'pending',
        push_attempts: 0,
      });
    } finally {
      caps.push = prev;
    }
  });

  it('the dispatch route is Admin-only', async () => {
    await http()
      .post('/notifications/dispatch')
      .set(auth(workerTok))
      .expect(403);
    await http()
      .post('/notifications/dispatch')
      .set(auth(parishTok))
      .expect(403);
  });

  it('a user reads only their own notifications, and marks only their own read', async () => {
    const mine = await seedNotification(workerId, 'Mine');
    await seedNotification(fixture.users.parish1.id, 'Not mine');
    const list = await http()
      .get('/notifications')
      .set(auth(workerTok))
      .expect(200);
    const bodies = (list.body as Array<{ body: string }>).map((n) => n.body);
    expect(bodies).toContain('Mine');
    expect(bodies).not.toContain('Not mine');
    await http()
      .post(`/notifications/${mine}/read`)
      .set(auth(parishTok))
      .expect(404);
  });

  /** Puts a fake real provider in place of the mock; the dispatcher reads the same map. */
  function swapPush(channel: MessageChannel): void {
    (
      messaging as unknown as { channels: Map<ChannelKind, MessageChannel> }
    ).channels.set('push', channel);
  }
});

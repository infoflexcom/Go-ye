/**
 * Phase 4.1 — provider adapters, quota accounting and channel selection.
 *
 * Nothing here talks to a vendor: `fetch` is injected, and the SMTP adapter is
 * exercised against a real in-process TCP server that speaks enough SMTP to
 * prove the conversation order. What is being asserted is the part that has
 * bitten real deployments — a wrong API key must not look like a delivered
 * message, a vendor outage must not spend the month's budget, and the cap must
 * hold when two sends race.
 */
import { Logger } from '@nestjs/common';
import { createServer, Server, Socket } from 'node:net';
import { DbService } from '../db/db.service';
import {
  MessageChannel,
  MockMessageChannel,
} from '../integrations/message-channel';
import {
  MessageQuotaService,
  UsageRow,
} from '../integrations/message-quota.service';
import {
  MessageBlocked,
  MessagingService,
} from '../integrations/messaging.service';
import { buildChannels } from '../integrations/integrations.module';
import {
  TermiiSmsChannel,
  TwilioSmsChannel,
} from '../integrations/channels/sms.channel';
import {
  FcmPushChannel,
  SmtpEmailChannel,
  WhatsAppCloudChannel,
} from '../integrations/channels/whatsapp-push-email.channel';
import { sendMailViaSmtp } from '../integrations/smtp-transport';

const caps = (sms: number) => ({
  sms,
  whatsapp: sms,
  push: sms,
  email: sms,
});

// ---------------------------------------------------------------- fake DB

/** Answers the three query shapes MessageQuotaService uses. */
class QuotaDb {
  rows: UsageRow[] = [];
  cap = 2;
  released: Array<[string, string]> = [];
  rejections: Array<[string, string]> = [];

  private find(channel: string, kind: string): UsageRow | undefined {
    return this.rows.find((r) => r.channel === channel && r.kind === kind);
  }

  async query<T = any>(sql: string, params: unknown[] = []): Promise<T[]> {
    const flat = sql.replace(/\s+/g, ' ').trim();
    const [channel, kind] = params as [string, string];

    if (
      flat.startsWith('INSERT INTO message_usage') &&
      flat.includes('$4::int')
    ) {
      // The cap check is in the WHERE of the upsert: this is the behaviour that
      // has to hold, so the fake reproduces it exactly.
      const cap = params[3] as number;
      let row = this.find(channel, kind);
      if (row && row.used >= cap) return [];
      if (!row) {
        row = { channel, kind, month: '2026-12', used: 0, rejected: 0 };
        this.rows.push(row);
      }
      row.used += 1;
      return [{ used: row.used }] as unknown as T[];
    }

    if (flat.startsWith('INSERT INTO message_usage')) {
      let row = this.find(channel, kind);
      if (!row) {
        row = { channel, kind, month: '2026-12', used: 0, rejected: 0 };
        this.rows.push(row);
      }
      row.rejected += 1;
      this.rejections.push([channel, kind]);
      return [] as T[];
    }

    if (flat.startsWith('UPDATE message_usage')) {
      const row = this.find(channel, kind);
      if (row) row.used = Math.max(0, row.used - 1);
      this.released.push([channel, kind]);
      return [] as T[];
    }

    if (flat.includes('sum(used)')) {
      const used = this.rows
        .filter(
          (r) => r.channel === channel && (!params[2] || r.kind === params[2]),
        )
        .reduce((s, r) => s + r.used, 0);
      return [{ used }] as unknown as T[];
    }

    if (flat.includes('FROM message_usage')) {
      return this.rows.map((r) => ({ ...r })) as unknown as T[];
    }
    return [] as T[];
  }
}

// ---------------------------------------------------------------- fetch fakes

const jsonResponse = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'content-type': 'application/json' },
  });

describe('SMS adapters', () => {
  it('Termii reports the vendor message id on success', async () => {
    const calls: Array<{ url: string; body: any }> = [];
    const channel = new TermiiSmsChannel(
      'key-123',
      'GoYe',
      'https://termii.test/send',
      (async (url: string, init: RequestInit) => {
        calls.push({ url, body: JSON.parse(String(init.body)) });
        return jsonResponse(200, { code: 'ok', message_id: 't-42' });
      }) as unknown as typeof fetch,
    );

    const result = await channel.send({
      to: '+2348012345678',
      body: 'Your code is 123456',
      kind: 'otp',
    });

    expect(result).toEqual({ accepted: true, providerId: 't-42' });
    expect(calls[0].body).toMatchObject({
      api_key: 'key-123',
      to: '+2348012345678',
      from: 'GoYe',
      sms: 'Your code is 123456',
      channel: 'generic',
    });
  });

  it('Termii 200 with a non-ok code is a failure, not a delivery', async () => {
    // Termii answers 200 for rejected sends; trusting the status alone reports
    // bounced codes as delivered.
    const channel = new TermiiSmsChannel(
      'key',
      'GoYe',
      'https://termii.test/send',
      (async () =>
        jsonResponse(200, {
          code: '400',
          message: 'bad sender',
        })) as unknown as typeof fetch,
    );
    const result = await channel.send({ to: '+1', body: 'x', kind: 'otp' });
    expect(result.accepted).toBe(false);
    expect(result.error).toContain('termii');
  });

  it('Termii never throws when the network is down', async () => {
    const channel = new TermiiSmsChannel(
      'key',
      'GoYe',
      'https://termii.test/send',
      (async () => {
        throw new Error('ECONNREFUSED');
      }) as unknown as typeof fetch,
    );
    await expect(
      channel.send({ to: '+1', body: 'x', kind: 'otp' }),
    ).resolves.toEqual({ accepted: false, error: 'termii unreachable' });
  });

  it('Twilio sends form-encoded basic auth and returns the SID', async () => {
    let seen: RequestInit | undefined;
    const channel = new TwilioSmsChannel('AC123', 'secret', '+1555000', (async (
      _url: string,
      init: RequestInit,
    ) => {
      seen = init;
      return jsonResponse(201, { sid: 'SM9' });
    }) as unknown as typeof fetch);
    const result = await channel.send({
      to: '+23480',
      body: 'hi',
      kind: 'otp',
    });
    expect(result).toEqual({ accepted: true, providerId: 'SM9' });
    expect(String(seen!.body)).toContain('To=%2B23480');
    expect((seen!.headers as Record<string, string>).authorization).toMatch(
      /^Basic /,
    );
  });
});

describe('WhatsApp, push and email adapters', () => {
  it('WhatsApp strips the leading + and returns the message id', async () => {
    let body: any;
    const channel = new WhatsAppCloudChannel('token', 'phone-1', (async (
      _url: string,
      init: RequestInit,
    ) => {
      body = JSON.parse(String(init.body));
      return jsonResponse(200, { messages: [{ id: 'wamid.1' }] });
    }) as unknown as typeof fetch);
    const result = await channel.send({
      to: '+2348012345678',
      body: 'Hello',
      kind: 'followup_reminder',
    });
    expect(result).toEqual({ accepted: true, providerId: 'wamid.1' });
    expect(body.to).toBe('2348012345678');
    expect(body.type).toBe('text');
  });

  it('FCM reports a rejected push and an unreachable service', async () => {
    const ok = new FcmPushChannel('proj', async () => 'tok', (async () =>
      jsonResponse(200, {
        name: 'projects/p/messages/1',
      })) as unknown as typeof fetch);
    await expect(
      ok.send({ to: 'device-1', body: 'x', kind: 'followup_reminder' }),
    ).resolves.toEqual({ accepted: true, providerId: 'projects/p/messages/1' });

    const down = new FcmPushChannel('proj', async () => 'tok', (async () => {
      throw new Error('offline');
    }) as unknown as typeof fetch);
    await expect(
      down.send({ to: 'device-1', body: 'x', kind: 'followup_reminder' }),
    ).resolves.toEqual({ accepted: false, error: 'fcm unreachable' });
  });

  it('FCM marks only a dead token as tokenInvalid, never a payload or outage error', async () => {
    const unregistered = (async () =>
      jsonResponse(404, {
        error: {
          code: 404,
          status: 'NOT_FOUND',
          message: 'Requested entity was not found.',
          details: [
            {
              '@type': 'type.googleapis.com/google.firebase.fcm.v1.FcmError',
              errorCode: 'UNREGISTERED',
            },
          ],
        },
      })) as unknown as typeof fetch;
    const ch = new FcmPushChannel('proj', async () => 'tok', unregistered);
    await expect(
      ch.send({ to: 'device-1', body: 'x', kind: 'followup_reminder' }),
    ).resolves.toEqual({
      accepted: false,
      error: 'fcm 404',
      tokenInvalid: true,
    });

    const badToken = (async () =>
      jsonResponse(400, {
        error: {
          code: 400,
          status: 'INVALID_ARGUMENT',
          message:
            'The registration token is not a valid FCM registration token',
        },
      })) as unknown as typeof fetch;
    const bad = new FcmPushChannel('proj', async () => 'tok', badToken);
    await expect(
      bad.send({ to: 'device-1', body: 'x', kind: 'followup_reminder' }),
    ).resolves.toMatchObject({ accepted: false, tokenInvalid: true });

    const badPayload = (async () =>
      jsonResponse(400, {
        error: {
          code: 400,
          status: 'INVALID_ARGUMENT',
          message: 'Invalid value at message.data',
        },
      })) as unknown as typeof fetch;
    const payload = new FcmPushChannel('proj', async () => 'tok', badPayload);
    await expect(
      payload.send({ to: 'device-1', body: 'x', kind: 'followup_reminder' }),
    ).resolves.toMatchObject({ accepted: false, tokenInvalid: false });

    const outage = (async () =>
      jsonResponse(503, {
        error: { code: 503, status: 'UNAVAILABLE', message: 'try later' },
      })) as unknown as typeof fetch;
    const down503 = new FcmPushChannel('proj', async () => 'tok', outage);
    await expect(
      down503.send({ to: 'device-1', body: 'x', kind: 'followup_reminder' }),
    ).resolves.toMatchObject({ accepted: false, tokenInvalid: false });
  });

  it('SMTP adapter refuses a message with no body before connecting', async () => {
    let called = false;
    const channel = new SmtpEmailChannel('smtp://h', 'a@b.c', async () => {
      called = true;
      return { accepted: true };
    });
    const result = await channel.send({ to: 'x@y.z', kind: 'announcement' });
    expect(result.accepted).toBe(false);
    expect(called).toBe(false);
  });
});

describe('SMTP transport against a real socket', () => {
  let server: Server;
  let port: number;
  const transcript: string[] = [];

  beforeAll(async () => {
    server = createServer((socket: Socket) => {
      let buffer = '';
      let inData = false;
      socket.write('220 test.local ESMTP\r\n');
      socket.on('data', (chunk: Buffer) => {
        buffer += chunk.toString('utf8');
        let idx: number;
        while ((idx = buffer.indexOf('\r\n')) >= 0) {
          const line = buffer.slice(0, idx);
          buffer = buffer.slice(idx + 2);
          transcript.push(line);
          const upper = line.toUpperCase();
          if (upper.startsWith('EHLO')) {
            socket.write('250-test.local\r\n250 AUTH PLAIN LOGIN\r\n');
          } else if (upper === 'STARTTLS') {
            // This fake does not speak TLS: the adapter must treat the refusal
            // as a failure instead of sending credentials in the clear.
            socket.write('454 TLS not available\r\n');
          } else if (upper.startsWith('MAIL FROM')) {
            socket.write('250 ok\r\n');
          } else if (upper.startsWith('RCPT TO')) {
            socket.write('250 ok\r\n');
          } else if (upper === 'DATA') {
            socket.write('354 go ahead\r\n');
            inData = true;
          } else if (upper === 'QUIT') {
            socket.write('221 bye\r\n');
            socket.end();
          }
        }
        if (inData && buffer.includes('\r\n.\r\n')) {
          inData = false;
          socket.write('250 queued\r\n');
        }
      });
    });
    await new Promise<void>((resolve) =>
      server.listen(0, '127.0.0.1', () => {
        port = (server.address() as { port: number }).port;
        resolve();
      }),
    );
  });

  afterAll(async () => {
    await new Promise<void>((resolve) => server.close(() => resolve()));
  });

  it('aborts when STARTTLS is refused rather than sending credentials', async () => {
    transcript.length = 0;
    const result = await sendMailViaSmtp({
      url: `smtp://user:pass@127.0.0.1:${port}`,
      from: 'noreply@goye.app',
      to: 'admin@goye.test',
      subject: 'Digest',
      body: 'hello',
    });
    expect(result.accepted).toBe(false);
    expect(result.error).toContain('STARTTLS');
    // The whole point: no AUTH and no message body after a refused upgrade.
    expect(transcript.some((l) => /^AUTH/i.test(l))).toBe(false);
    expect(transcript.some((l) => /^MAIL FROM/i.test(l))).toBe(false);
  });

  it('rejects a plaintext port 25 style URL and a malformed one', async () => {
    await expect(
      sendMailViaSmtp({
        url: 'smtp+plain://h:25',
        from: 'a@b',
        to: 'c@d',
        subject: 's',
        body: 'b',
      }),
    ).resolves.toEqual({
      accepted: false,
      error: 'SMTP_URL must be smtp:// or smtps://',
    });
    await expect(
      sendMailViaSmtp({
        url: 'not a url',
        from: 'a@b',
        to: 'c@d',
        subject: 's',
        body: 'b',
      }),
    ).resolves.toEqual({ accepted: false, error: 'invalid SMTP_URL' });
  });
});

describe('Monthly caps and usage', () => {
  it('the cap holds: the second message is refused, not queued', async () => {
    const db = new QuotaDb();
    db.cap = 1;
    const quota = new MessageQuotaService(db as unknown as DbService, caps(1));
    expect(await quota.take('sms', 'otp')).toBe(true);
    expect(await quota.take('sms', 'otp')).toBe(false);
  });

  it('a zero cap disables the channel without touching the database', async () => {
    const db = new QuotaDb();
    const quota = new MessageQuotaService(db as unknown as DbService, caps(0));
    expect(await quota.take('sms', 'otp')).toBe(false);
    expect(db.rows).toHaveLength(0);
  });

  it('a vendor failure returns the quota unit and counts a rejection', async () => {
    const db = new QuotaDb();
    const quota = new MessageQuotaService(db as unknown as DbService, caps(10));
    const failing: MessageChannel = {
      kind: 'sms',
      providerName: 'termii',
      send: async () => ({ accepted: false, error: 'termii 500' }),
    };
    const messaging = new MessagingService(
      db as unknown as DbService,
      quota,
      new Map([['sms', failing]]),
    );

    const result = await messaging.send({
      to: '+23480',
      body: 'code 123456',
      kind: 'otp',
    });

    expect(result.accepted).toBe(false);
    // One unit taken, one given back, one rejection recorded.
    expect(db.rows[0].used).toBe(0);
    expect(db.rows[0].rejected).toBe(1);
    expect(db.released).toEqual([['sms', 'otp']]);
  });

  it('a missing channel throws MessageBlocked instead of dropping the message', async () => {
    const db = new QuotaDb();
    const quota = new MessageQuotaService(db as unknown as DbService, caps(10));
    const messaging = new MessagingService(
      db as unknown as DbService,
      quota,
      new Map(),
    );
    await expect(
      messaging.send({ to: '+23480', body: 'x', kind: 'otp' }),
    ).rejects.toBeInstanceOf(MessageBlocked);
  });

  it('routes a tract share to WhatsApp, a reminder to SMS, and data to push', async () => {
    const db = new QuotaDb();
    const quota = new MessageQuotaService(db as unknown as DbService, caps(10));
    const messaging = new MessagingService(
      db as unknown as DbService,
      quota,
      new Map([
        ['sms', new MockMessageChannel('sms')],
        ['whatsapp', new MockMessageChannel('whatsapp')],
        ['push', new MockMessageChannel('push')],
      ]),
    );

    await messaging.send({ to: 'a', body: 'tract', kind: 'tract_share' });
    await messaging.send({
      to: 'b',
      body: 'call today',
      kind: 'followup_reminder',
    });
    await messaging.send({
      to: 'c',
      body: 'nudge',
      kind: 'followup_reminder',
      channel: 'push',
      data: { convertId: 'x' },
    });

    expect(db.rows.map((r) => `${r.channel}/${r.kind}`).sort()).toEqual([
      'push/followup_reminder',
      'sms/followup_reminder',
      'whatsapp/tract_share',
    ]);
  });

  it('the usage report separates spend from demand and leaves unlimited caps null', async () => {
    const db = new QuotaDb();
    db.rows = [
      { channel: 'sms', kind: 'otp', month: '2026-12', used: 1, rejected: 3 },
    ];
    const quota = new MessageQuotaService(db as unknown as DbService, caps(1));
    const messaging = new MessagingService(
      db as unknown as DbService,
      quota,
      new Map([['sms', new MockMessageChannel('sms')]]),
    );

    const report = await messaging.usageReport();
    const sms = report.channels.find((c) => c.kind === 'sms')!;
    expect(sms).toMatchObject({
      provider: 'mock',
      configured: true,
      sentThisMonth: 1,
      remaining: 0,
      allowsMessages: false,
    });
    // Not configured at all: no vendor, so nothing may be sent even though the
    // cap is untouched.
    const email = report.channels.find((c) => c.kind === 'email')!;
    expect(email.configured).toBe(false);
    expect(email.allowsMessages).toBe(false);
    expect(report.totals.rejected).toBe(3);
  });
});

describe('provider selection from configuration', () => {
  const quiet = new Logger('test');

  it('defaults every channel to the mock with no configuration', () => {
    const channels = buildChannels({}, quiet);
    expect([...channels.keys()].sort()).toEqual([
      'email',
      'push',
      'sms',
      'whatsapp',
    ]);
    for (const channel of channels.values()) {
      expect(channel.providerName).toBe('mock');
    }
  });

  it('selects Termii and Twilio when their credentials are present', () => {
    const termii = buildChannels(
      { SMS_PROVIDER: 'termii', TERMII_API_KEY: 'k', TERMII_SENDER_ID: 'GoYe' },
      quiet,
    );
    expect(termii.get('sms')!.providerName).toBe('termii');

    const twilio = buildChannels(
      {
        SMS_PROVIDER: 'twilio',
        TWILIO_ACCOUNT_SID: 'AC',
        TWILIO_AUTH_TOKEN: 't',
        TWILIO_FROM: '+1',
      },
      quiet,
    );
    expect(twilio.get('sms')!.providerName).toBe('twilio');
  });

  it('stays on the mock, loudly, when a provider is asked for without credentials', () => {
    const channels = buildChannels({ SMS_PROVIDER: 'termii' }, quiet);
    expect(channels.get('sms')!.providerName).toBe('mock');
  });

  it('push stays on the mock when FCM has a project but no credentials', () => {
    const channels = buildChannels(
      { PUSH_PROVIDER: 'fcm', FCM_PROJECT_ID: 'proj' },
      quiet,
    );
    expect(channels.get('push')!.providerName).toBe('mock');
  });

  it('selects WhatsApp Cloud, FCM and SMTP only when fully configured', () => {
    const channels = buildChannels(
      {
        WHATSAPP_PROVIDER: 'meta',
        WHATSAPP_TOKEN: 't',
        WHATSAPP_PHONE_ID: 'p',
        PUSH_PROVIDER: 'fcm',
        FCM_PROJECT_ID: 'proj',
        FCM_CLIENT_EMAIL: 'svc@goye.test',
        FCM_PRIVATE_KEY: 'unused-in-this-test',
        EMAIL_PROVIDER: 'smtp',
        SMTP_URL: 'smtps://u:p@smtp.test:465',
        SMTP_FROM: 'no-reply@goye.app',
      },
      quiet,
    );
    expect(channels.get('whatsapp')!.providerName).toBe('meta');
    expect(channels.get('push')!.providerName).toBe('fcm');
    expect(channels.get('email')!.providerName).toBe('smtp');

    const partial = buildChannels({ WHATSAPP_PROVIDER: 'meta' }, quiet);
    expect(partial.get('whatsapp')!.providerName).toBe('mock');
  });
});

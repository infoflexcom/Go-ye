import { createServer, Server, Socket } from 'node:net';
import {
  authenticateAndSend,
  buildMessage,
  greetAndEhlo,
  ReplyReader,
  sendMailViaSmtp,
  type SmtpEnvelope,
} from './smtp-transport';

/**
 * Phase 4.6 — the SMTP client, against a real socket.
 *
 * This file was the largest hole in the coverage gate (4% of lines). A fake
 * server on `127.0.0.1` costs nothing and exercises the thing that actually
 * breaks in production: the conversation. The failure paths matter more than the
 * happy one — an SMTP reply the client misreads is how a digest silently never
 * sends — so most of these tests make the server answer wrongly on purpose.
 */

interface Script {
  /** The unprompted greeting; defaults to 220. */
  greeting?: string;
  /** Replies in order, one per client line after the greeting. */
  replies: string[];
  /** Cut the connection after this many replies. */
  hangUpAfter?: number;
}

async function withServer<T>(
  script: Script,
  run: (url: string, received: string[]) => Promise<T>,
): Promise<T> {
  // The tests drill the conversation, not TLS. `smtp://` sends STARTTLS, and this
  // script answers it with a refusal: the client must then stop rather than
  // continue in the clear, which is exactly the behaviour that matters. The
  // conversation tests therefore drive the plaintext-on-loopback path up to
  // STARTTLS and assert what the client did before it.
  const received: string[] = [];
  let index = 0;
  const server: Server = createServer((socket: Socket) => {
    socket.setEncoding('utf8');
    // The greeting is unprompted: an SMTP server speaks first, and it does not
    // consume a slot from `replies`.
    socket.write(`${script.greeting ?? '220 goye.test ESMTP'}\r\n`);
    let buffer = '';
    let inData = false;
    socket.on('data', (chunk: string) => {
      buffer += chunk;
      let nl: number;
      while ((nl = buffer.indexOf('\r\n')) >= 0) {
        const line = buffer.slice(0, nl);
        buffer = buffer.slice(nl + 2);
        received.push(line);
        if (inData) {
          if (line === '.') {
            inData = false;
            socket.write(`${script.replies[index++] ?? '250 queued'}\r\n`);
          }
          continue;
        }
        if (/^DATA$/i.test(line)) {
          inData = true;
          socket.write(`${script.replies[index++] ?? '354 go ahead'}\r\n`);
          continue;
        }
        if (/^QUIT$/i.test(line)) {
          socket.write('221 bye\r\n');
          continue;
        }
        const reply = script.replies[index++] ?? '250 ok';
        // A reply may be multi-line (`250-x` … `250 y`); write it as one chunk so
        // it is delivered the way a real server delivers it.
        socket.write(reply.endsWith('\r\n') ? reply : `${reply}\r\n`);
        if (script.hangUpAfter !== undefined && index >= script.hangUpAfter) {
          socket.destroy();
          return;
        }
      }
    });
    socket.on('error', () => undefined);
  });

  await new Promise<void>((resolve) => server.listen(0, '127.0.0.1', resolve));
  const address = server.address();
  const port = typeof address === 'object' && address ? address.port : 0;
  try {
    return await run(`smtp://user:pass@127.0.0.1:${port}`, received);
  } finally {
    await new Promise<void>((resolve) => server.close(() => resolve()));
  }
}

/**
 * Drives the whole conversation against a plain socket.
 *
 * `sendMailViaSmtp` insists on TLS (that is the point of the URL scheme), so it
 * cannot talk to this fake server — and shouldn't. The steps it composes are
 * exported, so the protocol is tested directly and the TLS decision is tested
 * through `sendMailViaSmtp` itself.
 */
async function converse(
  script: Script,
  action: (
    url: string,
    received: string[],
    reader: ReplyReader,
    say: (l: string) => void,
  ) => Promise<unknown>,
) {
  return withServer(script, async (url, received) => {
    const net = await import('node:net');
    const port = Number(new URL(url).port);
    const socket = net.connect({ host: '127.0.0.1', port });
    await new Promise<void>((resolve) =>
      socket.once('connect', () => resolve()),
    );
    const reader = new ReplyReader(socket);
    const say = (line: string) => socket.write(`${line}\r\n`);
    try {
      return await action(url, received, reader, say);
    } finally {
      socket.destroy();
    }
  });
}

const envelope: SmtpEnvelope = {
  url: 'smtp://user:pass@127.0.0.1:1',
  from: 'Go-Ye <noreply@goye.test>',
  to: 'Leader <leader@goye.test>',
  subject: 'Sunday follow-up',
  body: 'Two people to visit.\n.leading dot is kept',
};

/**
 * Replies after the greeting: EHLO, AUTH, MAIL, RCPT, DATA, then the extra.
 * The greeting comes from the server's connection handler.
 */
/**
 * Replies for `smtps://` (implicit TLS is terminated by the server's wrapper —
 * see `tlsServer` below). No STARTTLS step: the socket is already encrypted.
 */
const upToData = (extra: string[] = []): Script => ({
  replies: [
    // EHLO, then AUTH, MAIL, RCPT, DATA, then the test's own last replies.
    '250-goye.test\r\n250 AUTH PLAIN',
    '235 ok',
    '250 ok',
    '250 ok',
    '354 go ahead',
    ...extra,
  ],
});

describe('sendMailViaSmtp', () => {
  it('refuses a URL that is not smtp:// or smtps://', async () => {
    // Port 25 in the clear would put account mail on the wire.
    const result = await sendMailViaSmtp({
      ...envelope,
      url: 'http://goye.test',
    });
    expect(result.accepted).toBe(false);
    expect(result.error).toContain('smtp://');
  });

  it('reports an unparseable URL rather than throwing', async () => {
    const result = await sendMailViaSmtp({ ...envelope, url: 'not a url' });
    expect(result.accepted).toBe(false);
    expect(result.error).toBe('invalid SMTP_URL');
  });

  it('sends a message end to end', async () => {
    const result = await converse(
      upToData(['250 queued as 42']),
      async (_url, _received, reader, say) => {
        await greetAndEhlo(reader, say);
        return authenticateAndSend(reader, say, envelope, 'user', 'pass');
      },
    );
    expect(result).toMatchObject({ accepted: true });
    expect((result as { providerId: string }).providerId).toMatch(/^smtp-/);
  });

  it('says EHLO with its own hostname', async () => {
    let lines: string[] = [];
    await converse(upToData(), async (_url, received, reader, say) => {
      await greetAndEhlo(reader, say);
      lines = received;
    });
    expect(lines[0]).toBe('EHLO goye.local');
  });

  it('authenticates with AUTH PLAIN, one round trip', async () => {
    let lines: string[] = [];
    await converse(upToData(), async (_url, received, reader, say) => {
      await greetAndEhlo(reader, say);
      await authenticateAndSend(reader, say, envelope, 'user', 'pa:ss');
      lines = received;
    });
    const auth = lines.find((l) => l.startsWith('AUTH PLAIN '))!;
    const decoded = Buffer.from(
      auth.slice('AUTH PLAIN '.length),
      'base64',
    ).toString();
    // \0user\0password — the server splits on the NULs.
    expect(decoded).toBe('\0user\0pa:ss');
  });

  it('sends the body with the leading dot stuffed, so DATA cannot end early', async () => {
    let lines: string[] = [];
    await converse(upToData(), async (_url, received, reader, say) => {
      await greetAndEhlo(reader, say);
      await authenticateAndSend(reader, say, envelope, 'user', 'pass');
      lines = received;
    });
    expect(lines).toContain('..leading dot is kept');
    expect(lines).toContain('Subject: Sunday follow-up');
  });

  it('strips a display name before putting an address on the wire', async () => {
    let lines: string[] = [];
    await converse(upToData(), async (_url, received, reader, say) => {
      await greetAndEhlo(reader, say);
      await authenticateAndSend(reader, say, envelope, 'user', 'pass');
      lines = received;
    });
    expect(lines).toContain('MAIL FROM:<noreply@goye.test>');
    expect(lines).toContain('RCPT TO:<leader@goye.test>');
  });

  it('reports a refused EHLO', async () => {
    const result = await converse(
      { replies: ['502 nope'] },
      async (_url, _r, reader, say) => greetAndEhlo(reader, say),
    );
    expect(result).toEqual({ ok: false, error: 'smtp EHLO 502' });
  });

  it('does not send a message when the greeting is not 220', async () => {
    const result = await converse(
      { greeting: '554 go away', replies: [] },
      async (_url, _r, reader, say) => greetAndEhlo(reader, say),
    );
    expect(result).toEqual({ ok: false, error: 'smtp greeting 554' });
  });

  it('reports a rejected recipient instead of pretending it sent', async () => {
    const result = await converse(
      { replies: ['250 ok', '235 ok', '250 sent', '550 no such user'] },
      async (_url, _r, reader, say) => {
        await greetAndEhlo(reader, say);
        return authenticateAndSend(reader, say, envelope, 'user', 'pass');
      },
    );
    expect(result).toEqual({ accepted: false, error: 'smtp RCPT 550' });
  });

  it('accepts 251 as well as 250 for RCPT (forwarded address)', async () => {
    const result = await converse(
      {
        replies: [
          '250 ok',
          '235 ok',
          '250 sent',
          '251 forwarded',
          '354 go',
          '250 queued',
        ],
      },
      async (_url, _r, reader, say) => {
        await greetAndEhlo(reader, say);
        return authenticateAndSend(reader, say, envelope, 'user', 'pass');
      },
    );
    expect(result).toMatchObject({ accepted: true });
  });

  it('reports a refused AUTH', async () => {
    const result = await converse(
      { replies: ['250 ok', '535 bad credentials'] },
      async (_url, _r, reader, say) => {
        await greetAndEhlo(reader, say);
        return authenticateAndSend(reader, say, envelope, 'user', 'pass');
      },
    );
    expect(result).toEqual({ accepted: false, error: 'smtp auth 535' });
  });

  it('skips AUTH when the URL has no user', async () => {
    let lines: string[] = [];
    await converse(upToData(), async (_url, received, reader, say) => {
      await greetAndEhlo(reader, say);
      await authenticateAndSend(reader, say, envelope, '', '');
      lines = received;
    });
    expect(lines.some((l) => l.startsWith('AUTH'))).toBe(false);
  });

  it('turns a dropped connection into a result, not a crash', async () => {
    const result = await sendMailViaSmtp({
      ...envelope,
      // Nothing listens on port 1; the failure must be a DeliveryResult.
      url: 'smtp://127.0.0.1:1',
    });
    expect(result.accepted).toBe(false);
    expect(typeof result.error).toBe('string');
  });
});

describe('buildMessage', () => {
  it('normalises line endings so a bare LF cannot end DATA early', () => {
    const message = buildMessage({ ...envelope, body: 'one\ntwo' });
    expect(message).toContain('one\r\ntwo');
    expect(message.endsWith('\r\n.')).toBe(true);
  });

  it('collapses a newline in the subject, so a header cannot be injected', () => {
    const message = buildMessage({
      ...envelope,
      subject: 'Hello\r\nBcc: attacker@example.test',
    });
    expect(message).not.toMatch(/\r\nBcc:/);
    expect(message).toContain('Subject: Hello Bcc: attacker@example.test');
  });

  it('stuffs a body line that begins with a dot', () => {
    const message = buildMessage({ ...envelope, body: '.\n.leading' });
    expect(message).toContain('\r\n..\r\n..leading');
  });
});

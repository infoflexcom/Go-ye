import { connect as netConnect, Socket } from 'node:net';
import { connect as tlsConnect, TLSSocket } from 'node:tls';
import { DeliveryResult } from './message-channel';

export interface SmtpEnvelope {
  url: string;
  from: string;
  to: string;
  subject: string;
  body: string;
}

/**
 * Reads one (possibly multi-line) SMTP reply: `250-first`, `250-last`.
 *
 * The listener is attached in the constructor, not in `next()`. Attaching it per
 * call loses a reply that arrives between two awaits — which is exactly what
 * happens with a fast server: the greeting's reader is built *after* the greeting
 * has been awaited, so the EHLO reply can land on a socket nobody is listening to
 * and the send stalls until the timeout. Found by the socket tests.
 */
export class ReplyReader {
  private buffer = '';
  private queue: string[] = [];
  private resolveNext: ((line: string) => void) | null = null;
  private failure: Error | null = null;

  constructor(private readonly socket: Socket | TLSSocket) {
    socket.setEncoding('utf8');
    socket.on('data', (chunk: string) => {
      this.buffer += chunk;
      const lines = this.buffer.split('\r\n');
      this.buffer = lines.pop() ?? '';
      for (const line of lines) this.push(line);
    });
    socket.on('error', () => {
      this.failure = new Error('smtp connection error');
      this.pump();
    });
    socket.on('close', () => {
      this.failure ??= new Error('smtp connection closed');
      this.pump();
    });
  }

  private push(line: string): void {
    // `250-first` continues; only the final line of a reply is a complete reply.
    if (/^\d{3}-/.test(line)) return;
    // `250`, `250 text`; the space is required (or the line ends). `\d{3} ?`
    // would also match `250-free text`, and the reply that only has a
    // continuation line would then be swallowed silently.
    if (!/^\d{3}(?: |$)/.test(line)) return;
    this.queue.push(line);
    this.pump();
  }

  private pump(): void {
    if (!this.resolveNext) return;
    if (this.queue.length > 0) {
      const settle = this.resolveNext;
      this.resolveNext = null;
      clearTimeout(this.timer);
      settle(this.queue.shift()!);
      return;
    }
    // A closed socket with nothing buffered fails the pending read. (`250-first`
    // continuation lines are skipped in `push`, so they must never leave a
    // waiter thinking it has been answered.)
    if (this.failure) {
      this.resolveNext = null;
      clearTimeout(this.timer);
      this.rejectPending();
    }
  }

  private rejectPending: () => void = () => undefined;
  private timer: NodeJS.Timeout | undefined;

  next(timeoutMs = 15_000): Promise<{ code: number; text: string }> {
    return new Promise((resolve, reject) => {
      if (this.failure && this.queue.length === 0) {
        reject(this.failure);
        return;
      }
      const take = (line: string): { code: number; text: string } => {
        const m = /^(\d{3}) ?(.*)$/.exec(line)!;
        return { code: Number(m[1]), text: m[2] };
      };
      if (this.queue.length > 0) {
        resolve(take(this.queue.shift()!));
        return;
      }
      this.rejectPending = () => reject(new Error('smtp timeout'));
      this.timer = setTimeout(() => {
        this.resolveNext = null;
        this.rejectPending();
      }, timeoutMs);
      this.resolveNext = (line: string) => resolve(take(line));
    });
  }
}

function openSocket(
  host: string,
  port: number,
  tls: boolean,
): Promise<Socket | TLSSocket> {
  return new Promise((resolve, reject) => {
    const socket = tls
      ? tlsConnect({ host, port, servername: host })
      : netConnect({ host, port });
    socket.once('connect', () => resolve(socket));
    socket.once('error', reject);
    socket.setTimeout(15_000, () => reject(new Error('smtp connect timeout')));
  });
}

const stripAddress = (value: string): string =>
  value.replace(/^.*</, '').replace(/>.*$/, '').trim();

/**
 * Greeting + EHLO, the prefix of every session.
 *
 * Split out so the conversation can be driven against a plain socket in a test:
 * the production path only ever reaches [authenticateAndSend] over a socket that
 * `openSocket` has already encrypted, and this split keeps that guarantee (the
 * tests cannot smuggle a plaintext send into the product by using the helper).
 */
export async function greetAndEhlo(
  reader: ReplyReader,
  say: (line: string) => void,
): Promise<{ ok: true; error?: undefined } | { ok: false; error: string }> {
  const greeting = await reader.next();
  if (greeting.code !== 220) {
    return { ok: false, error: `smtp greeting ${greeting.code}` };
  }
  say('EHLO goye.local');
  const ehlo = await reader.next();
  if (ehlo.code !== 250) {
    return { ok: false, error: `smtp EHLO ${ehlo.code}` };
  }
  return { ok: true };
}

/** AUTH (when the URL carries a user), MAIL, RCPT, DATA. */
export async function authenticateAndSend(
  reader: ReplyReader,
  say: (line: string) => void,
  envelope: SmtpEnvelope,
  user: string,
  pass: string,
): Promise<DeliveryResult> {
  if (user) {
    // AUTH PLAIN is one round trip and both vendors this targets support it.
    const token = Buffer.from(`\0${user}\0${pass}`).toString('base64');
    say(`AUTH PLAIN ${token}`);
    const auth = await reader.next();
    if (auth.code !== 235) {
      return { accepted: false, error: `smtp auth ${auth.code}` };
    }
  }

  say(`MAIL FROM:<${stripAddress(envelope.from)}>`);
  const mail = await reader.next();
  if (mail.code !== 250) {
    return { accepted: false, error: `smtp MAIL ${mail.code}` };
  }

  say(`RCPT TO:<${stripAddress(envelope.to)}>`);
  const rcpt = await reader.next();
  if (rcpt.code !== 250 && rcpt.code !== 251) {
    return { accepted: false, error: `smtp RCPT ${rcpt.code}` };
  }

  say('DATA');
  const dataReady = await reader.next();
  if (dataReady.code !== 354) {
    return { accepted: false, error: `smtp DATA ${dataReady.code}` };
  }

  say(buildMessage(envelope));
  const queued = await reader.next();
  if (queued.code !== 250) {
    return { accepted: false, error: `smtp queue ${queued.code}` };
  }

  // Best effort goodbye: a server that never answers QUIT has still accepted the
  // message, so this must not change the result.
  say('QUIT');
  return { accepted: true, providerId: `smtp-${Date.now()}` };
}

/** The DATA payload: headers, then the body with CRLF normalised and dot-stuffed. */
export function buildMessage(envelope: SmtpEnvelope): string {
  // A bare CR/LF in the body would end DATA early and let a crafted subject
  // inject a second message; CRLF normalisation plus dot-stuffing closes it.
  const headers = [
    `From: ${stripAddress(envelope.from)}`,
    `To: ${stripAddress(envelope.to)}`,
    `Subject: ${envelope.subject.replace(/[\r\n]+/g, ' ')}`,
    `Date: ${new Date().toUTCString()}`,
    'MIME-Version: 1.0',
    'Content-Type: text/plain; charset=utf-8',
  ].join('\r\n');
  const body = envelope.body
    .replace(/\r\n/g, '\n')
    .replace(/\n/g, '\r\n')
    .replace(/^\./gm, '..');
  return `${headers}\r\n\r\n${body}\r\n.`;
}

/**
 * Minimal SMTP client: greeting, EHLO, optional STARTTLS, AUTH PLAIN, MAIL/RCPT/
 * DATA. Roughly 200 lines instead of a dependency tree, for the two things this
 * product sends by email (an admin digest and pilot feedback).
 *
 * Only `smtp://` (STARTTLS, default 587) and `smtps://` (implicit TLS, default
 * 465) are accepted: a plaintext session on port 25 would put account mail on the
 * wire, so the URL scheme is load bearing.
 *
 * Written as a straight-line conversation — every step awaits a reply — because a
 * callback state machine here was impossible to review and easy to desync.
 */
export async function sendMailViaSmtp(
  envelope: SmtpEnvelope,
): Promise<DeliveryResult> {
  let parsed: URL;
  try {
    parsed = new URL(envelope.url);
  } catch {
    return { accepted: false, error: 'invalid SMTP_URL' };
  }
  const implicitTls = parsed.protocol === 'smtps:';
  if (!implicitTls && parsed.protocol !== 'smtp:') {
    return { accepted: false, error: 'SMTP_URL must be smtp:// or smtps://' };
  }
  const host = parsed.hostname;
  const port = Number(parsed.port || (implicitTls ? 465 : 587));
  const user = decodeURIComponent(parsed.username);
  const pass = decodeURIComponent(parsed.password);

  let socket: Socket | TLSSocket | null = null;
  try {
    socket = await openSocket(host, port, implicitTls);
    let reader = new ReplyReader(socket);
    const say = (line: string) => socket!.write(`${line}\r\n`);

    const hello = await greetAndEhlo(reader, say);
    if (!hello.ok) return { accepted: false, error: hello.error };

    if (!implicitTls) {
      say('STARTTLS');
      const ready = await reader.next();
      if (ready.code !== 220) {
        return { accepted: false, error: `smtp STARTTLS ${ready.code}` };
      }
      socket.destroy();
      // STARTTLS means: re-open over TLS, then start the conversation again.
      socket = await openSocket(host, port, true);
      reader = new ReplyReader(socket);
      say('EHLO goye.local');
      const again = await reader.next();
      if (again.code !== 250) {
        return {
          accepted: false,
          error: `smtp EHLO after STARTTLS ${again.code}`,
        };
      }
    }

    return await authenticateAndSend(reader, say, envelope, user, pass);
  } catch (err) {
    return { accepted: false, error: (err as Error).message };
  } finally {
    socket?.destroy();
  }
}

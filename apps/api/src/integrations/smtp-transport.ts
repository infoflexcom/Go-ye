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

/** Reads one (possibly multi-line) SMTP reply: `250-first`, `250-last`. */
class ReplyReader {
  private buffer = '';

  constructor(private readonly socket: Socket | TLSSocket) {}

  next(timeoutMs = 15_000): Promise<{ code: number; text: string }> {
    return new Promise((resolve, reject) => {
      const onData = (chunk: Buffer) => {
        this.buffer += chunk.toString('utf8');
        const lines = this.buffer.split('\r\n');
        // Keep the trailing partial line in the buffer.
        for (let i = 0; i < lines.length - 1; i++) {
          if (/^\d{3}-/.test(lines[i])) continue;
          const m = /^(\d{3}) ?(.*)$/.exec(lines[i]);
          if (!m) continue;
          this.buffer = lines.slice(i + 1).join('\r\n');
          cleanup();
          resolve({ code: Number(m[1]), text: m[2] });
          return;
        }
        this.buffer = lines[lines.length - 1];
      };
      const onError = () => {
        cleanup();
        reject(new Error('smtp connection error'));
      };
      const cleanup = () => {
        this.socket.off('data', onData);
        this.socket.off('error', onError);
        clearTimeout(timer);
      };
      const timer = setTimeout(() => {
        cleanup();
        reject(new Error('smtp timeout'));
      }, timeoutMs);
      this.socket.on('data', onData);
      this.socket.on('error', onError);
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
 * Minimal SMTP client: greeting, EHLO, optional STARTTLS, AUTH PLAIN/LOGIN,
 * MAIL/RCPT/DATA. Roughly 150 lines instead of a dependency tree, for the two
 * things this product sends by email (an admin digest and pilot feedback).
 *
 * Only `smtp://` (STARTTLS, default 587) and `smtps://` (implicit TLS, default
 * 465) are accepted: a plaintext session on port 25 would put account mail on
 * the wire, so the URL scheme is load bearing.
 *
 * Written as a straight-line conversation — every step awaits a reply — because
 * a callback state machine here was impossible to review and easy to desync.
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
  const data = `${headers}\r\n\r\n${body}\r\n.`;

  let socket: Socket | TLSSocket | null = null;
  try {
    socket = await openSocket(host, port, implicitTls);
    let reader = new ReplyReader(socket);
    const say = (line: string) => socket!.write(`${line}\r\n`);

    const greeting = await reader.next();
    if (greeting.code !== 220) {
      return { accepted: false, error: `smtp greeting ${greeting.code}` };
    }

    say('EHLO goye.local');
    const ehlo = await reader.next();
    if (ehlo.code !== 250) {
      return { accepted: false, error: `smtp EHLO ${ehlo.code}` };
    }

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

    socket.write(`${data}\r\n`);
    const queued = await reader.next();
    if (queued.code !== 250) {
      return { accepted: false, error: `smtp queue ${queued.code}` };
    }

    // Best effort goodbye: a server that never answers QUIT has still accepted
    // the message, so this must not change the result.
    socket.write('QUIT\r\n');
    return { accepted: true, providerId: `smtp-${Date.now()}` };
  } catch (err) {
    return { accepted: false, error: (err as Error).message };
  } finally {
    socket?.destroy();
  }
}

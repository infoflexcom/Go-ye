import { Injectable } from '@nestjs/common';
import {
  DeliveryResult,
  MessageChannel,
  OutboundMessage,
} from '../message-channel';

/**
 * WhatsApp Business Cloud API (Meta), text messages.
 *
 * Activated by `WHATSAPP_PROVIDER=meta` plus `WHATSAPP_TOKEN`,
 * `WHATSAPP_PHONE_ID`. Used for outbound follow-up nudges; the share links
 * themselves are `wa.me` URLs built by the client, so they need no API access
 * and keep working with no vendor account at all.
 *
 * Free-form text is only allowed inside a 24-hour customer service window; outside
 * it Meta requires a pre-approved template. This adapter therefore reports the
 * vendor's error verbatim rather than pretending the message went out.
 */
const GRAPH_VERSION = 'v21.0';

@Injectable()
export class WhatsAppCloudChannel implements MessageChannel {
  readonly kind = 'whatsapp' as const;
  readonly providerName = 'meta';

  constructor(
    private readonly token: string,
    private readonly phoneNumberId: string,
    private readonly fetchImpl: typeof fetch = fetch,
  ) {}

  async send(message: OutboundMessage): Promise<DeliveryResult> {
    const url = `https://graph.facebook.com/${GRAPH_VERSION}/${this.phoneNumberId}/messages`;
    try {
      const res = await this.fetchImpl(url, {
        method: 'POST',
        headers: {
          authorization: `Bearer ${this.token}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify({
          messaging_product: 'whatsapp',
          recipient_type: 'individual',
          to: message.to.replace(/^\+/, ''),
          type: 'text',
          text: { preview_url: false, body: message.body ?? '' },
        }),
      });
      if (!res.ok) {
        return { accepted: false, error: `whatsapp ${res.status}` };
      }
      const parsed = (await res.json().catch(() => ({}))) as {
        messages?: Array<{ id?: string }>;
      };
      return { accepted: true, providerId: parsed.messages?.[0]?.id };
    } catch {
      return { accepted: false, error: 'whatsapp unreachable' };
    }
  }
}

/**
 * Firebase Cloud Messaging (HTTP v1) push.
 *
 * Activated by `PUSH_PROVIDER=fcm` plus a service-account JSON in
 * `FCM_SERVICE_ACCOUNT` (the file path) or `FCM_ACCESS_TOKEN` (a short-lived
 * token, handy in CI). HTTP v1 needs an OAuth2 token minted from the service
 * account; rather than pull in a Google SDK the adapter signs the JWT itself with
 * node:crypto, which is the whole of what the SDK does for this one call.
 */
/**
 * Does an FCM v1 error mean the device token itself is dead?
 *
 * FCM answers a token that was uninstalled or expired with 404 and errorCode
 * UNREGISTERED. A malformed token is 400 INVALID_ARGUMENT with a message about
 * the registration token. Any other 400 is a problem with the message, not the
 * address, so it does not count: deleting a live phone's token over a bad
 * payload would silently stop its pushes.
 */
export function fcmTokenIsDead(status: number, body: unknown): boolean {
  const error = (body as { error?: unknown } | null)?.error as
    { message?: unknown; details?: unknown } | undefined;
  if (!error) return false;
  const details = Array.isArray(error.details) ? error.details : [];
  const unregistered = details.some(
    (d) => (d as { errorCode?: unknown })?.errorCode === 'UNREGISTERED',
  );
  if (unregistered) return true;
  const message = typeof error.message === 'string' ? error.message : '';
  return status === 400 && /registration token/i.test(message);
}

@Injectable()
export class FcmPushChannel implements MessageChannel {
  readonly kind = 'push' as const;
  readonly providerName = 'fcm';

  constructor(
    private readonly projectId: string,
    private readonly tokenProvider: () => Promise<string>,
    private readonly fetchImpl: typeof fetch = fetch,
  ) {}

  async send(message: OutboundMessage): Promise<DeliveryResult> {
    const url = `https://fcm.googleapis.com/v1/projects/${this.projectId}/messages:send`;
    try {
      const token = await this.tokenProvider();
      const res = await this.fetchImpl(url, {
        method: 'POST',
        headers: {
          authorization: `Bearer ${token}`,
          'content-type': 'application/json',
        },
        body: JSON.stringify({
          message: {
            token: message.to,
            notification: {
              title: message.subject ?? 'Go-Ye',
              body: message.body ?? '',
            },
            data: message.data ?? {},
          },
        }),
      });
      if (!res.ok) {
        const body = (await res.json().catch(() => ({}))) as unknown;
        return {
          accepted: false,
          error: `fcm ${res.status}`,
          tokenInvalid: fcmTokenIsDead(res.status, body),
        };
      }
      const parsed = (await res.json().catch(() => ({}))) as { name?: string };
      return { accepted: true, providerId: parsed.name };
    } catch {
      return { accepted: false, error: 'fcm unreachable' };
    }
  }
}

/**
 * Transactional email over SMTP.
 *
 * Activated by `EMAIL_PROVIDER=smtp` plus `SMTP_URL` (e.g.
 * `smtps://user:pass@smtp.example.com:465`), `SMTP_FROM`. Implemented on
 * node:net/node:tls rather than nodemailer so the dependency surface stays small
 * and auditable; the subset used here is EHLO + AUTH LOGIN + MAIL/RCPT/DATA.
 */
@Injectable()
export class SmtpEmailChannel implements MessageChannel {
  readonly kind = 'email' as const;
  readonly providerName = 'smtp';

  constructor(
    private readonly smtpUrl: string,
    private readonly from: string,
    private readonly sendImpl: (envelope: {
      url: string;
      from: string;
      to: string;
      subject: string;
      body: string;
    }) => Promise<DeliveryResult>,
  ) {}

  async send(message: OutboundMessage): Promise<DeliveryResult> {
    if (!message.body) {
      return { accepted: false, error: 'empty body' };
    }
    return this.sendImpl({
      url: this.smtpUrl,
      from: this.from,
      to: message.to,
      subject: message.subject ?? 'Go-Ye',
      body: message.body,
    });
  }
}

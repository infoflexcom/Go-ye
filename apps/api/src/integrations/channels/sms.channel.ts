import { Injectable, Logger } from '@nestjs/common';
import {
  DeliveryResult,
  MessageChannel,
  OutboundMessage,
} from '../message-channel';

/**
 * Termii SMS (Nigeria-first: local sender ids, naira credit, DND-aware routes).
 *
 * Activated by `SMS_PROVIDER=termii` plus `TERMII_API_KEY`. Unconfigured calls
 * to the real API are a configuration error, not a silent success: a login code
 * the user never receives is worse than a visible failure.
 *
 * https://developers.termii.com/messaging-api  (POST /api/sms/send)
 */
const TERMII_ENDPOINT = 'https://api.ng.termii.com/api/sms/send';

@Injectable()
export class TermiiSmsChannel implements MessageChannel {
  readonly kind = 'sms' as const;
  readonly providerName = 'termii';
  private readonly logger = new Logger(TermiiSmsChannel.name);

  constructor(
    private readonly apiKey: string,
    private readonly senderId: string,
    private readonly baseUrl: string = TERMII_ENDPOINT,
    private readonly fetchImpl: typeof fetch = fetch,
  ) {}

  async send(message: OutboundMessage): Promise<DeliveryResult> {
    try {
      const res = await this.fetchImpl(this.baseUrl, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({
          api_key: this.apiKey,
          to: message.to,
          from: this.senderId,
          sms: message.body ?? '',
          type: 'plain',
          channel: 'generic',
        }),
      });
      const text = await res.text();
      if (!res.ok) {
        this.logger.warn(`termii rejected a message: ${res.status}`);
        return { accepted: false, error: `termii ${res.status}` };
      }
      // Termii answers 200 with `{code: "ok", message_id: "..."}` or an error
      // payload; trusting only the status code would report bounces as sent.
      let parsed: { code?: string; message_id?: string } = {};
      try {
        parsed = JSON.parse(text) as { code?: string; message_id?: string };
      } catch {
        // Non-JSON success body: treat as accepted, no id to report.
      }
      if (parsed.code && parsed.code !== 'ok') {
        return { accepted: false, error: `termii code ${parsed.code}` };
      }
      return { accepted: true, providerId: parsed.message_id };
    } catch (err) {
      // No recipient, no body, no api_key in the log line.
      this.logger.warn(`termii unreachable: ${(err as Error).message}`);
      return { accepted: false, error: 'termii unreachable' };
    }
  }
}

/**
 * Twilio Messages API.
 *
 * Activated by `SMS_PROVIDER=twilio` plus `TWILIO_ACCOUNT_SID`,
 * `TWILIO_AUTH_TOKEN` and `TWILIO_FROM`. Basic auth, form encoded.
 */
@Injectable()
export class TwilioSmsChannel implements MessageChannel {
  readonly kind = 'sms' as const;
  readonly providerName = 'twilio';
  private readonly logger = new Logger(TwilioSmsChannel.name);

  constructor(
    private readonly accountSid: string,
    private readonly authToken: string,
    private readonly from: string,
    private readonly fetchImpl: typeof fetch = fetch,
  ) {}

  async send(message: OutboundMessage): Promise<DeliveryResult> {
    const url = `https://api.twilio.com/2010-04-01/Accounts/${this.accountSid}/Messages.json`;
    try {
      const res = await this.fetchImpl(url, {
        method: 'POST',
        headers: {
          authorization: `Basic ${Buffer.from(`${this.accountSid}:${this.authToken}`).toString('base64')}`,
          'content-type': 'application/x-www-form-urlencoded',
        },
        body: new URLSearchParams({
          To: message.to,
          From: this.from,
          Body: message.body ?? '',
        }).toString(),
      });
      if (!res.ok) {
        this.logger.warn(`twilio rejected a message: ${res.status}`);
        return { accepted: false, error: `twilio ${res.status}` };
      }
      const parsed = (await res.json().catch(() => ({}))) as { sid?: string };
      return { accepted: true, providerId: parsed.sid };
    } catch (err) {
      this.logger.warn(`twilio unreachable: ${(err as Error).message}`);
      return { accepted: false, error: 'twilio unreachable' };
    }
  }
}

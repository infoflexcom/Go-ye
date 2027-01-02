/**
 * Outbound message delivery, one interface per channel.
 *
 * Phase 4 replaced the single mock SMS class with this layer so that every
 * outbound message — login codes, follow-up reminders, tract shares — goes
 * through the same quota check and shows up in the same usage report. A channel
 * is chosen at boot from configuration; when nothing is configured the `mock`
 * implementation stays in place, so dev and CI never need vendor credentials.
 *
 * Nothing in this file logs a message body or a recipient: a code, a phone
 * number and a convert's name are all personal data (NDPR art. 1.3, GDPR
 * art. 32). Only the channel, the message kind and a hash of the recipient are
 * recorded.
 */
export type ChannelKind = 'sms' | 'whatsapp' | 'push' | 'email';

/** Why a message was sent. Kept as a closed set so usage can be reported per kind. */
export type MessageKind =
  | 'otp'
  | 'followup_reminder'
  | 'escalation'
  | 'tract_share'
  | 'announcement'
  | 'assignment';

export interface OutboundMessage {
  /** E.164 phone for SMS/WhatsApp, device token for push, address for email. */
  to: string;
  /** Force a channel; otherwise it is derived from the kind (see MessagingService). */
  channel?: ChannelKind;
  /** Rendered body. Never persisted or logged by this layer. */
  body?: string;
  /** Subject line (email only). */
  subject?: string;
  /** Deep-link payload (push only). */
  data?: Record<string, string>;
  kind: MessageKind;
}

export interface DeliveryResult {
  /** True when the vendor accepted the message for delivery. */
  accepted: boolean;
  /** Vendor-side id, when the vendor returns one. */
  providerId?: string;
  /** Why delivery failed. Safe to log: must not echo the recipient or body. */
  error?: string;
  /**
   * The vendor says this recipient address is dead (FCM: unregistered or not a
   * valid registration token). The caller deletes the address, because no retry
   * will ever reach it. Never set for a transient or payload failure.
   */
  tokenInvalid?: boolean;
}

/**
 * A channel adapter. Implementations must never throw for a vendor failure:
 * a transport error is a `{accepted: false}` result, because the caller has to
 * keep working when Termii is down (a follow-up reminder must not take the API
 * with it).
 */
export interface MessageChannel {
  readonly kind: ChannelKind;
  /** Name of the configured backend: `mock`, `termii`, `twilio`, `fcm`, `smtp`. */
  readonly providerName: string;
  send(message: OutboundMessage): Promise<DeliveryResult>;
}

/** In-memory channel used by dev, CI and the test suite. */
export class MockMessageChannel implements MessageChannel {
  readonly sent: Array<OutboundMessage & { at: Date }> = [];

  constructor(readonly kind: ChannelKind) {}

  get providerName(): string {
    return 'mock';
  }

  async send(message: OutboundMessage): Promise<DeliveryResult> {
    this.sent.push({ ...message, at: new Date() });
    return { accepted: true, providerId: `mock-${this.sent.length}` };
  }

  /** Dev/test helper: the most recent body sent to an address. */
  lastBodyFor(to: string): string | undefined {
    return [...this.sent].reverse().find((m) => m.to === to)?.body;
  }

  lastCodeFor(to: string): string | undefined {
    const body = this.lastBodyFor(to);
    return body?.match(/\b(\d{6})\b/)?.[1];
  }

  clear(): void {
    this.sent.length = 0;
  }
}

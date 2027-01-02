import { Inject, Injectable, Logger } from '@nestjs/common';
import { MessagingService } from '../integrations/messaging.service';

/**
 * SMS delivery for authentication codes.
 *
 * Phase 2 shipped a mock provider. Phase 4 routes codes through
 * [MessagingService] so every outbound SMS counts against the monthly cap and
 * appears in the usage report; the vendor itself (Termii, Twilio, or the mock)
 * is chosen from configuration in `IntegrationsModule`.
 *
 * The interface is unchanged on purpose: `AuthService` and the test helpers call
 * `send`/`lastCodeFor`, so swapping vendors touches no call site.
 */
export interface SmsProvider {
  send(to: string, message: string): Promise<void>;
  /** Dev/test only: the most recent code sent to a number. */
  lastCodeFor(phone: string): string | undefined;
  clear(): void;
}

export const SMS_PROVIDER = 'SMS_PROVIDER';

@Injectable()
export class ChannelSmsProvider implements SmsProvider {
  private readonly logger = new Logger(ChannelSmsProvider.name);
  /** Codes the mock captured, keyed by phone. Empty in production. */
  private readonly mockCodes = new Map<string, string>();

  constructor(
    @Inject(MessagingService) private readonly messaging: MessagingService,
  ) {}

  async send(to: string, message: string): Promise<void> {
    const code = message.match(/\b(\d{6})\b/)?.[1];
    try {
      const result = await this.messaging.send({
        to,
        body: message,
        kind: 'otp',
        channel: 'sms',
      });
      if (!result.accepted) {
        // Login must not hang on a dead vendor; the user retries.
        this.logger.warn(`OTP delivery failed: ${result.error ?? 'unknown'}`);
        return;
      }
      if (this.messaging.channel('sms')?.providerName === 'mock' && code) {
        this.mockCodes.set(to, code);
        // Dev only: the code has to be readable somewhere, and this branch only
        // runs when the mock channel is configured.
        this.logger.log(`[MOCK SMS] code issued for a login attempt`);
      }
    } catch (err) {
      // MessageBlocked (cap reached / no channel) lands here. Authentication
      // still answers as if a code was sent, so the endpoint cannot be used to
      // probe whether the cap is exhausted.
      this.logger.warn(`OTP not sent: ${(err as Error).message}`);
    }
  }

  lastCodeFor(phone: string): string | undefined {
    const captured = this.mockCodes.get(phone);
    if (captured) return captured;
    // Fall back to the mock channel's own record (the fixture logs in as many
    // users, and the channel keeps every body it captured).
    const channel = this.messaging.channel('sms') as
      { lastCodeFor?: (to: string) => string | undefined } | undefined;
    return channel?.lastCodeFor?.(phone);
  }

  clear(): void {
    this.mockCodes.clear();
    const channel = this.messaging.channel('sms') as
      { clear?: () => void } | undefined;
    channel?.clear?.();
  }
}

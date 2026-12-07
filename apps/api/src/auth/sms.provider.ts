import { Injectable, Logger } from '@nestjs/common';

/**
 * SMS delivery abstraction.
 *
 * Phase 2 ships a MOCK provider: it records the code so the OTP flow is fully
 * testable without paid credits. Twilio/Termii are wired in Phase 4 (integration
 * & security) behind this same interface — no call site changes.
 */
export interface SmsProvider {
  send(to: string, message: string): Promise<void>;
  /** Dev/test only: the most recent code sent to a number. */
  lastCodeFor(phone: string): string | undefined;
  clear(): void;
}

export const SMS_PROVIDER = 'SMS_PROVIDER';

@Injectable()
export class MockSmsProvider implements SmsProvider {
  private readonly logger = new Logger(MockSmsProvider.name);
  private readonly sent: Array<{ to: string; message: string; code?: string }> =
    [];

  async send(to: string, message: string): Promise<void> {
    const match = message.match(/\b(\d{6})\b/);
    this.sent.push({ to, message, code: match?.[1] });
    // Never log a real code in production; in dev this is the whole point.
    this.logger.log(`[MOCK SMS] to=${to} code=${match?.[1] ?? 'n/a'}`);
  }

  lastCodeFor(phone: string): string | undefined {
    return [...this.sent].reverse().find((s) => s.to === phone)?.code;
  }

  clear(): void {
    this.sent.length = 0;
  }
}

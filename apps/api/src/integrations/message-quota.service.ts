import { Inject, Injectable, Logger, Optional } from '@nestjs/common';
import { createHash } from 'crypto';
import { DbService } from '../db/db.service';
import { ChannelKind, MessageKind } from './message-channel';

/** A channel and the backend behind it, for the usage report. */
export interface ChannelStatus {
  kind: ChannelKind;
  provider: string;
  configured: boolean;
  monthlyCap: number;
  sentThisMonth: number;
  /** null = unlimited. */
  remaining: number | null;
  /** False when the monthly cap is reached or the channel has no vendor. */
  allowsMessages: boolean;
}

export interface UsageRow {
  channel: string;
  kind: string;
  month: string;
  used: number;
  rejected: number;
}

export interface UsageReport {
  month: string;
  generatedAt: string;
  channels: ChannelStatus[];
  byKind: UsageRow[];
  totals: { used: number; cap: number; rejected: number };
}

/** DI token for cap overrides; absent means [CAP_DEFAULTS]. */
export const MESSAGE_CAPS = 'MESSAGE_CAPS';

const CAP_DEFAULTS: Record<ChannelKind, number> = {
  sms: Number(process.env.SMS_MONTHLY_CAP ?? 2000),
  whatsapp: Number(process.env.WHATSAPP_MONTHLY_CAP ?? 500),
  push: Number(process.env.PUSH_MONTHLY_CAP ?? 20_000),
  email: Number(process.env.EMAIL_MONTHLY_CAP ?? 5000),
};

/**
 * Monthly quota accounting for outbound messages.
 *
 * Counted from `message_usage` (one row per channel/kind/month, incremented
 * atomically) rather than from an in-memory counter, so a restart cannot reset
 * the budget and two API instances cannot spend it twice.
 *
 * A recipient is recorded only as a SHA-256 of the normalised address: enough to
 * answer "did this number get a code?" during support, useless in a breach dump.
 */
@Injectable()
export class MessageQuotaService {
  private readonly logger = new Logger(MessageQuotaService.name);

  /**
   * @param caps override the configured caps (tests, and a deployment that wants
   *   per-process budgets). Injected by token so Nest does not try to resolve the
   *   plain-object default as a provider; unset means the environment values
   *   captured at boot.
   */
  constructor(
    private readonly db: DbService,
    @Optional()
    @Inject(MESSAGE_CAPS)
    private readonly caps: Record<ChannelKind, number> = CAP_DEFAULTS,
  ) {}

  capFor(kind: ChannelKind): number {
    const value = this.caps[kind];
    return Number.isFinite(value) && value >= 0 ? value : 0;
  }

  static month(now: Date = new Date()): string {
    return now.toISOString().slice(0, 7);
  }

  /** Hash used as the recipient key in usage rows and audit entries. */
  static recipientHash(address: string): string {
    return createHash('sha256')
      .update(address.trim().toLowerCase())
      .digest('hex')
      .slice(0, 32);
  }

  /**
   * Spend one unit of quota for (channel, kind). Returns false when the month's
   * cap is already reached; the caller then refuses the message rather than
   * sending it unbilled.
   */
  async take(channel: ChannelKind, kind: MessageKind): Promise<boolean> {
    const month = MessageQuotaService.month();
    const cap = this.capFor(channel);
    if (cap === 0) return false;
    const rows = await this.db.query<{ used: number }>(
      `INSERT INTO message_usage (channel, kind, month, used, updated_at)
       VALUES ($1::text, $2::text, $3::text, 1, now())
       ON CONFLICT (channel, kind, month) DO UPDATE
         SET used = message_usage.used + 1,
             updated_at = now()
       WHERE message_usage.used < $4::int
       RETURNING used`,
      [channel, kind, month, cap],
    );
    return Boolean(rows[0]);
  }

  /**
   * Returns an unspent unit when the vendor refused the message, so a Termii
   * outage does not quietly consume the month's SMS budget.
   */
  async release(channel: ChannelKind, kind: MessageKind): Promise<void> {
    const month = MessageQuotaService.month();
    await this.db.query(
      `UPDATE message_usage SET used = greatest(used - 1, 0), updated_at = now()
        WHERE channel = $1::text AND kind = $2::text AND month = $3::text`,
      [channel, kind, month],
    );
  }

  /** Records a message the cap refused, so the report shows demand, not just spend. */
  async recordRejection(
    channel: ChannelKind,
    kind: MessageKind,
  ): Promise<void> {
    const month = MessageQuotaService.month();
    await this.db.query(
      `INSERT INTO message_usage (channel, kind, month, used, rejected, updated_at)
       VALUES ($1::text, $2::text, $3::text, 0, 1, now())
       ON CONFLICT (channel, kind, month) DO UPDATE
         SET rejected = message_usage.rejected + 1,
             updated_at = now()`,
      [channel, kind, month],
    );
  }

  /** Latest usage of one channel/kind pair this month (0 when never used). */
  async usedThisMonth(
    channel: ChannelKind,
    kind?: MessageKind,
  ): Promise<number> {
    const month = MessageQuotaService.month();
    const rows = await this.db.query<{ used: number }>(
      `SELECT COALESCE(sum(used), 0)::int AS used
         FROM message_usage
        WHERE channel = $1::text AND month = $2::text
          AND ($3::text IS NULL OR kind = $3::text)`,
      [channel, month, kind ?? null],
    );
    return rows[0]?.used ?? 0;
  }

  /** Rows for the usage report; includes months with rejections but no spend. */
  async rows(month = MessageQuotaService.month()): Promise<UsageRow[]> {
    return this.db.query<UsageRow>(
      `SELECT channel, kind, month, used::int AS used, rejected::int AS rejected
         FROM message_usage
        WHERE month = $1::text
        ORDER BY channel, kind`,
      [month],
    );
  }
}

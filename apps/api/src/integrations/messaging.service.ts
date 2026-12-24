import { Injectable, Logger } from '@nestjs/common';
import { DbService } from '../db/db.service';
import {
  ChannelKind,
  DeliveryResult,
  MessageChannel,
  OutboundMessage,
} from './message-channel';
import {
  ChannelStatus,
  MessageQuotaService,
  UsageReport,
} from './message-quota.service';

/** Thrown when a message cannot be attempted. Callers decide whether that is fatal. */
export class MessageBlocked extends Error {
  constructor(
    readonly channel: ChannelKind,
    readonly reason: 'cap_reached' | 'not_configured',
  ) {
    super(`Message blocked on ${channel}: ${reason}`);
  }
}

/**
 * The one door out of the API for outbound messages.
 *
 * Order is deliberate: quota is taken *before* the vendor call, so a burst of
 * requests cannot overspend a monthly cap while the first send is in flight; if
 * the vendor then refuses, the unit is given back. Every attempt — sent, refused
 * by the cap, or rejected by the vendor — lands in `message_usage`, which is what
 * `/admin/messages/usage` reports and what the Admin console shows.
 */
@Injectable()
export class MessagingService {
  private readonly logger = new Logger(MessagingService.name);

  constructor(
    private readonly db: DbService,
    private readonly quota: MessageQuotaService,
    private readonly channels: Map<ChannelKind, MessageChannel>,
  ) {}

  channel(kind: ChannelKind): MessageChannel | undefined {
    return this.channels.get(kind);
  }

  /** True when a real vendor (or the mock) is wired for this channel. */
  isConfigured(kind: ChannelKind): boolean {
    return this.channels.has(kind);
  }

  /**
   * Sends one message, or throws [MessageBlocked].
   *
   * Never throws for a vendor-side failure: the caller gets
   * `{accepted: false, error}` and decides. A follow-up reminder must not fail a
   * request just because Termii is down.
   */
  async send(message: OutboundMessage): Promise<DeliveryResult> {
    const kind = this.channelFor(message);
    const channel = this.channels.get(kind);
    if (!channel) {
      await this.quota.recordRejection(kind, message.kind);
      throw new MessageBlocked(kind, 'not_configured');
    }
    const allowed = await this.quota.take(kind, message.kind);
    if (!allowed) {
      await this.quota.recordRejection(kind, message.kind);
      this.logger.warn(
        `monthly cap reached for ${kind}/${message.kind}; message refused`,
      );
      throw new MessageBlocked(kind, 'cap_reached');
    }

    const result = await channel.send(message);
    if (!result.accepted) {
      // The quota unit was not spent: give it back and count the rejection.
      await this.quota.release(kind, message.kind);
      await this.quota.recordRejection(kind, message.kind);
      this.logger.warn(
        `delivery failed on ${kind}/${message.kind}: ${result.error ?? 'unknown'}`,
      );
    }
    return result;
  }

  /**
   * Which channel a message travels on.
   *
   * Explicit `channel` wins; otherwise a reminder to a phone goes by SMS and
   * anything with data goes by push. Kept as one function so a new message kind
   * cannot quietly pick a channel nobody budgeted for.
   */
  private channelFor(message: OutboundMessage): ChannelKind {
    if (message.channel) return message.channel;
    if (message.kind === 'tract_share') return 'whatsapp';
    if (message.data) return 'push';
    return 'sms';
  }

  /** Everything the Admin usage screen needs, one round trip. */
  async usageReport(): Promise<UsageReport> {
    const month = MessageQuotaService.month();
    const kinds: ChannelKind[] = ['sms', 'whatsapp', 'push', 'email'];
    const rows = await this.quota.rows(month);

    const channels: ChannelStatus[] = kinds.map((kind) => {
      const used = rows
        .filter((r) => r.channel === kind)
        .reduce((sum, r) => sum + r.used, 0);
      const cap = this.quota.capFor(kind);
      const configured = this.isConfigured(kind);
      return {
        kind,
        provider: this.channels.get(kind)?.providerName ?? 'none',
        configured,
        monthlyCap: cap,
        sentThisMonth: used,
        remaining: cap === 0 ? null : Math.max(0, cap - used),
        allowsMessages: configured && cap > 0 && used < cap,
      };
    });

    return {
      month,
      generatedAt: new Date().toISOString(),
      channels,
      byKind: rows,
      totals: {
        used: rows.reduce((s, r) => s + r.used, 0),
        // The cap is per channel, not per (channel, kind) row, so summing the
        // rows would count a channel's budget once per kind it used.
        cap: channels.reduce((s, c) => s + c.monthlyCap, 0),
        rejected: rows.reduce((s, r) => s + r.rejected, 0),
      },
    };
  }
}

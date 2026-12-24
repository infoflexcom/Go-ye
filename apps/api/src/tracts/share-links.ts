/**
 * Share-link construction for Module A (Phase 4.1).
 *
 * A WhatsApp share needs no vendor account: `https://wa.me/<number>?text=…` opens
 * WhatsApp with the message pre-filled, so every soul-winner can share from a
 * phone that has WhatsApp installed while the church pays nothing. The BUSINESS
 * Cloud API is only used for outbound reminders the API itself sends.
 *
 * The trackable link is inside the text, which is what makes an open countable
 * (`GET /t/:token`). Keeping the ordering — link first, then message — matters:
 * WhatsApp truncates long pre-filled text in some clients.
 */
export interface ShareLinkInput {
  /** Public origin that serves the tract page, e.g. https://goye.app/t */
  baseUrl: string;
  token: string;
  title: string;
  /** Body text for a text tract; omitted for slides/video (the link carries them). */
  body?: string | null;
  channel: 'whatsapp' | 'sms' | 'link';
  /** Recipient, E.164. Absent = the user picks a chat in WhatsApp/SMS. */
  to?: string;
}

const MAX_TEXT = 1200;

/** Trims to a sentence-ish boundary so a share never cuts mid-word. */
function clip(text: string, limit: number): string {
  if (text.length <= limit) return text;
  const cut = text.slice(0, limit);
  const lastSpace = cut.lastIndexOf(' ');
  return `${cut.slice(0, lastSpace > 0 ? lastSpace : limit)}…`;
}

export function shareMessage(input: Omit<ShareLinkInput, 'channel'>): string {
  const link = `${input.baseUrl.replace(/\/+$/, '')}/${input.token}`;
  const excerpt = input.body
    ? clip(input.body.replace(/\s+/g, ' ').trim(), 400)
    : '';
  // Link first: WhatsApp collapses long text and some clients only show the head.
  return [excerpt, `${input.title} — ${link}`]
    .filter(Boolean)
    .join('\n\n')
    .slice(0, MAX_TEXT);
}

export function buildShareLink(input: ShareLinkInput): {
  /** The link the church can count (what goes in the share text). */
  trackableLink: string;
  /** A tappable deep link that opens the chosen app; null for a plain link. */
  appLink: string | null;
  /** The message body that the app pre-fills. */
  text: string;
} {
  const trackableLink = `${input.baseUrl.replace(/\/+$/, '')}/${input.token}`;
  const text = shareMessage(input);
  const encoded = encodeURIComponent(text);

  if (input.channel === 'whatsapp') {
    // wa.me needs digits only; without a recipient WhatsApp opens its own picker
    // (https://wa.me/?text=…), which is the common case for a soul-winner.
    const digits = (input.to ?? '').replace(/[^\d]/g, '');
    return {
      trackableLink,
      appLink: `https://wa.me/${digits ? digits : ''}?text=${encoded}`,
      text,
    };
  }
  if (input.channel === 'sms') {
    // RFC 5724: sms:<number>?body=<text> — used by the client's share sheet.
    return {
      trackableLink,
      appLink: `sms:${input.to ?? ''}?&body=${encoded}`,
      text,
    };
  }
  return { trackableLink, appLink: null, text };
}

/**
 * Share-link construction (Phase 4.1).
 *
 * A WhatsApp share is the one integration that needs no vendor account, so it is
 * the one every leader actually uses; the link format is therefore load bearing.
 * These cases pin the parts a phone client is picky about: digits-only recipient,
 * the URL-encoded text, the trackable token inside the message, and truncation.
 */
import { buildShareLink, shareMessage } from '../tracts/share-links';

describe('share links', () => {
  it('builds a wa.me link with digits only and the text encoded', () => {
    const link = buildShareLink({
      baseUrl: 'https://goye.app/t',
      token: 'AbC123',
      title: 'Who is Jesus?',
      body: 'God loves you.',
      channel: 'whatsapp',
      to: '+234 801 234 5678',
    });
    expect(link.trackableLink).toBe('https://goye.app/t/AbC123');
    expect(link.appLink).toMatch(/^https:\/\/wa\.me\/2348012345678\?text=/);
    expect(decodeURIComponent(link.appLink!.split('text=')[1])).toContain(
      'https://goye.app/t/AbC123',
    );
    expect(link.text).toContain('God loves you.');
  });

  it('opens the WhatsApp picker when no recipient is given', () => {
    const link = buildShareLink({
      baseUrl: 'https://goye.app/t',
      token: 't1',
      title: 'Title',
      channel: 'whatsapp',
    });
    expect(link.appLink).toBe(
      'https://wa.me/?text=Title%20%E2%80%94%20https%3A%2F%2Fgoye.app%2Ft%2Ft1',
    );
  });

  it('builds an sms: URI and a plain link for the link channel', () => {
    const sms = buildShareLink({
      baseUrl: 'https://goye.app/t',
      token: 't2',
      title: 'Title',
      channel: 'sms',
      to: '+2348012345678',
    });
    expect(sms.appLink).toMatch(/^sms:\+2348012345678\?&body=/);

    const plain = buildShareLink({
      baseUrl: 'https://goye.app/t/',
      token: 't3',
      title: 'Title',
      channel: 'link',
    });
    expect(plain.appLink).toBeNull();
    expect(plain.trackableLink).toBe('https://goye.app/t/t3');
  });

  it('truncates a long body at a word boundary and keeps the link', () => {
    const body = Array(200).fill('salvation').join(' ');
    const message = shareMessage({
      baseUrl: 'https://goye.app/t',
      token: 'tok',
      title: 'Long',
      body,
    });
    expect(message.length).toBeLessThanOrEqual(1200);
    expect(message).toContain('https://goye.app/t/tok');
    // Never ends mid-word before the ellipsis.
    const excerpt = message.split('\n\n')[0];
    expect(excerpt.endsWith('…')).toBe(true);
    expect(excerpt.slice(0, -1).trim().endsWith('salvation')).toBe(true);
  });

  it('omits the excerpt for a media tract', () => {
    const message = shareMessage({
      baseUrl: 'https://goye.app/t',
      token: 'tok',
      title: 'Watch this',
      body: null,
    });
    expect(message).toBe('Watch this — https://goye.app/t/tok');
  });
});

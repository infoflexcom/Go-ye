import { randomBytes } from 'crypto';
import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { DbService, RequestUser } from '../db/db.service';
import { buildShareLink } from './share-links';

export interface Tract {
  id: string;
  title: string;
  language: string;
  kind: 'text' | 'slides' | 'video';
  body: string | null;
  media_url: string | null;
  thumbnail_url: string | null;
  is_published: boolean;
  created_at: string;
  updated_at: string;
}

export interface TractShare {
  id: string;
  tract_id: string;
  tract_title: string;
  channel: string;
  trackable_link: string;
  share_token: string;
  opens: number;
  org_unit_id: string;
  created_at: string;
  /** Deep link that opens WhatsApp/SMS with the message pre-filled (Phase 4.1). */
  share_link: string | null;
  /** The pre-filled message, so a client that cannot open a deep link can copy it. */
  share_text: string;
}

export interface TractAnalytics {
  shares: number;
  opens: number;
  openRate: number;
  byChannel: Array<{ channel: string; shares: number; opens: number }>;
  byTract: Array<{
    tractId: string;
    title: string;
    shares: number;
    opens: number;
  }>;
}

/**
 * Module A — digital tract sharing.
 *
 * Publishing is Admin-only (it is church-wide content, not unit data). Sharing is
 * open to every level and always carries a trackable token; opening a link is
 * the only unauthenticated write in the API, and it is deliberately minimal:
 * the token identifies the share, nothing else is trusted from the request.
 */
@Injectable()
export class TractsService {
  constructor(private readonly db: DbService) {}

  async list(user: RequestUser, language?: string): Promise<Tract[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<Tract>(
        `SELECT id, title, language, kind, body, media_url, thumbnail_url,
                is_published, created_at, updated_at
           FROM tracts
          WHERE is_published
            AND ($1::text IS NULL OR language = $1::text)
          ORDER BY language, title`,
        [language ?? null],
      );
      return res.rows;
    });
  }

  /** Admin CMS: everything, drafts included. */
  async listAll(user: RequestUser): Promise<Tract[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<Tract>(
        `SELECT id, title, language, kind, body, media_url, thumbnail_url,
                is_published, created_at, updated_at
           FROM tracts ORDER BY created_at DESC`,
      );
      return res.rows;
    });
  }

  async get(user: RequestUser, id: string): Promise<Tract> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<Tract>(
        `SELECT id, title, language, kind, body, media_url, thumbnail_url,
                is_published, created_at, updated_at
           FROM tracts WHERE id = $1`,
        [id],
      );
      if (!res.rows[0]) throw new NotFoundException('Tract not found.');
      return res.rows[0];
    });
  }

  async create(
    user: RequestUser,
    dto: {
      title: string;
      language: string;
      kind: 'text' | 'slides' | 'video';
      body?: string;
      mediaUrl?: string;
      thumbnailUrl?: string;
      isPublished?: boolean;
    },
  ): Promise<Tract> {
    if (dto.kind === 'text' && !dto.body) {
      throw new BadRequestException('A text tract needs a body.');
    }
    if (dto.kind !== 'text' && !dto.mediaUrl) {
      throw new BadRequestException(`${dto.kind} tract needs a media URL.`);
    }
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<Tract>(
        `INSERT INTO tracts (title, language, kind, body, media_url, thumbnail_url,
                             is_published, created_by_user_id)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8)
         RETURNING id, title, language, kind, body, media_url, thumbnail_url,
                   is_published, created_at, updated_at`,
        [
          dto.title,
          dto.language,
          dto.kind,
          dto.body ?? null,
          dto.mediaUrl ?? null,
          dto.thumbnailUrl ?? null,
          dto.isPublished ?? false,
          user.id,
        ],
      );
      return res.rows[0];
    });
  }

  async publish(
    user: RequestUser,
    id: string,
    published: boolean,
  ): Promise<Tract> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<Tract>(
        `UPDATE tracts SET is_published = $2, updated_at = now()
          WHERE id = $1
          RETURNING id, title, language, kind, body, media_url, thumbnail_url,
                    is_published, created_at, updated_at`,
        [id, published],
      );
      if (!res.rows[0]) throw new NotFoundException('Tract not found.');
      return res.rows[0];
    });
  }

  /** Creates a share + its trackable link. */
  async share(
    user: RequestUser,
    tractId: string,
    channel: string,
    orgUnitId?: string,
    baseUrl = 'https://goye.app/t',
  ): Promise<TractShare> {
    return this.db.asUser(user.id, async (c) => {
      const tract = await c.query<{ id: string }>(
        'SELECT id FROM tracts WHERE id = $1 AND is_published',
        [tractId],
      );
      if (!tract.rows[0])
        throw new NotFoundException('Tract not found or unpublished.');

      const unit = orgUnitId ?? user.orgUnitId;
      if (!unit) throw new BadRequestException('A share needs an org unit.');

      const token = randomBytes(12).toString('base64url');
      const link = `${baseUrl}/${token}`;
      const res = await c.query<TractShare & { body: string | null }>(
        `WITH inserted AS (
           INSERT INTO tract_shares (tract_id, shared_by_user_id, channel,
                                     trackable_link, share_token, org_unit_id)
           VALUES ($1,$2,$3,$4,$5,$6)
           RETURNING *
         )
         SELECT i.id, i.tract_id, t.title AS tract_title, i.channel,
                i.trackable_link, i.share_token, i.opens, i.org_unit_id, i.created_at,
                t.body
           FROM inserted i JOIN tracts t ON t.id = i.tract_id`,
        [tractId, user.id, channel, link, token, unit],
      );
      const row = res.rows[0];
      // The deep link is computed, never stored: a changed base URL or a fixed
      // wa.me format must apply to old shares too, and storing it would freeze
      // both forever.
      const built = buildShareLink({
        baseUrl,
        token,
        title: row.tract_title,
        body: row.body,
        channel: channel as 'whatsapp' | 'sms' | 'link',
      });
      return {
        ...row,
        share_link: built.appLink,
        share_text: built.text,
      };
    });
  }

  /** Shares made in my subtree, with open counts. */
  async shares(user: RequestUser): Promise<TractShare[]> {
    return this.db.asUser(user.id, async (c) => {
      const res = await c.query<TractShare>(
        `SELECT s.id, s.tract_id, t.title AS tract_title, s.channel,
                s.trackable_link, s.share_token, s.opens, s.org_unit_id, s.created_at
           FROM tract_shares s JOIN tracts t ON t.id = s.tract_id
          ORDER BY s.created_at DESC
          LIMIT 200`,
      );
      return res.rows;
    });
  }

  /**
   * Records an open for a token. Runs as the system connection because the
   * recipient of a WhatsApp link has no account: there is no user identity to
   * scope by, and the only write is an insert keyed by an unguessable token.
   */
  async recordOpen(
    token: string,
    userAgent?: string,
    ipHash?: string,
  ): Promise<{ tract: Tract; shareId: string }> {
    const found = await this.db.asSystem(async (c) => {
      const res = await c.query<{ id: string; tract_id: string }>(
        'SELECT id, tract_id FROM tract_shares WHERE share_token = $1',
        [token],
      );
      return res.rows[0];
    });
    if (!found) throw new NotFoundException('That link is not valid.');

    // A write, so it uses the explicit write path (asSystem is read-only by
    // design; D-4). Same narrow justification: the recipient of a shared link
    // has no account, and the token is the only credential involved.
    await this.db.asSystemWrite(async (c) => {
      await c.query(
        `INSERT INTO tract_views (share_id, tract_id, user_agent, viewer_ip_hash)
         VALUES ($1,$2,$3,$4)`,
        [found.id, found.tract_id, userAgent ?? null, ipHash ?? null],
      );
      await c.query('UPDATE tract_shares SET opens = opens + 1 WHERE id = $1', [
        found.id,
      ]);
    });

    const tract = await this.db.asSystem(async (c) => {
      const res = await c.query<Tract>(
        `SELECT id, title, language, kind, body, media_url, thumbnail_url,
                is_published, created_at, updated_at
           FROM tracts WHERE id = $1`,
        [found.tract_id],
      );
      return res.rows[0];
    });
    return { tract, shareId: found.id };
  }

  async analytics(user: RequestUser): Promise<TractAnalytics> {
    return this.db.asUser(user.id, async (c) => {
      const totals = await c.query<{ shares: number; opens: number }>(
        `SELECT count(*)::int AS shares, COALESCE(sum(opens), 0)::int AS opens
           FROM tract_shares`,
      );
      const byChannel = await c.query(
        `SELECT channel, count(*)::int AS shares, COALESCE(sum(opens),0)::int AS opens
           FROM tract_shares GROUP BY channel ORDER BY shares DESC`,
      );
      const byTract = await c.query(
        `SELECT t.id AS "tractId", t.title,
                count(s.*)::int AS shares, COALESCE(sum(s.opens),0)::int AS opens
           FROM tracts t LEFT JOIN tract_shares s ON s.tract_id = t.id
          GROUP BY t.id, t.title ORDER BY shares DESC`,
      );
      const shares = totals.rows[0]?.shares ?? 0;
      const opens = totals.rows[0]?.opens ?? 0;
      return {
        shares,
        opens,
        openRate: shares === 0 ? 0 : Math.round((100 * opens) / shares),
        byChannel: byChannel.rows,
        byTract: byTract.rows,
      };
    });
  }
}

/**
 * Phase 8.3 — feedback and the feature-request log.
 *
 * The failures worth testing here are the quiet ones: a message filed under
 * someone else's name, an inbox that shows a user what other people wrote, a
 * vote count that drifts, and a "shipped" idea with no release a user can look up.
 *
 * These are unit tests over a fake client, so they prove the *shape* of the SQL
 * and the validation, not that PostgreSQL accepts it. The migration itself was
 * executed against a real PostgreSQL 16 and its CHECK constraints, the vote
 * primary key and the touch trigger were each made to fail on purpose — see
 * PROGRESS.md 8.3.
 */
import { BadRequestException, NotFoundException } from '@nestjs/common';
import { RequestUser } from '../db/db.service';
import {
  FEATURE_STATUSES,
  FEEDBACK_CATEGORIES,
  FEEDBACK_STATUSES,
  FeedbackService,
  MAX_BODY,
} from './feedback.service';

const USER: RequestUser = {
  id: '11111111-1111-4111-8111-111111111111',
  role: 'SOUL_WINNER',
  orgUnitId: '22222222-2222-4222-8222-222222222222',
  name: 'Ada Obi',
};

const ADMIN: RequestUser = {
  id: '33333333-3333-4333-8333-333333333333',
  role: 'ADMIN',
  orgUnitId: null,
  name: 'Admin',
};

interface Call {
  sql: string;
  params: unknown[];
}

/**
 * A fake `db`. Each statement is answered by the first responder whose matcher
 * matches, so a test pins the SQL it cares about without depending on order.
 */
function dbFor(responders: { match: RegExp | string; rows: unknown[] }[]): {
  db: never;
  calls: Call[];
} {
  const calls: Call[] = [];
  const answer = (sql: string) => {
    const hit = responders.find((r) =>
      typeof r.match === 'string' ? sql.includes(r.match) : r.match.test(sql),
    );
    return { rows: hit ? hit.rows : [] };
  };
  const tx = {
    query: async (sql: string, params: unknown[] = []) => {
      calls.push({ sql, params });
      return answer(sql);
    },
  };
  const db = {
    asUser: (_id: string, fn: (c: unknown) => Promise<unknown>) => fn(tx),
    query: async (sql: string, params: unknown[] = []) => {
      calls.push({ sql, params });
      return answer(sql).rows;
    },
  } as never;
  return { db, calls };
}

describe('FeedbackService — sending feedback', () => {
  it('files the message as the caller, not as whoever the body names', async () => {
    const { db, calls } = dbFor([
      { match: 'INSERT INTO feedback', rows: [{ id: 'f1', status: 'new' }] },
    ]);
    const service = new FeedbackService(db);

    await service.create(USER, { category: 'bug', body: 'Broken list' });

    const insert = calls.find((c) => c.sql.includes('INSERT INTO feedback'));
    expect(insert).toBeDefined();
    // $1 is the caller's id; the author fields come from the token, never the DTO.
    expect(insert!.params[0]).toBe(USER.id);
    expect(insert!.params[1]).toBe('Ada Obi');
    expect(insert!.params[2]).toBe('SOUL_WINNER');
  });

  it('trims the body and refuses one that is only whitespace', async () => {
    const { db } = dbFor([]);
    const service = new FeedbackService(db);

    await expect(
      service.create(USER, { category: 'bug', body: '   \n  ' }),
    ).rejects.toThrow(BadRequestException);
  });

  it('refuses an unknown category before it reaches a CHECK constraint', async () => {
    const { db } = dbFor([]);
    const service = new FeedbackService(db);

    // A 400 with a field, not a 500 from the database.
    await expect(
      service.create(USER, { category: 'nonsense' as never, body: 'hello' }),
    ).rejects.toThrow(BadRequestException);
  });

  it('bounds a body longer than the column', async () => {
    const { db, calls } = dbFor([
      { match: 'INSERT INTO feedback', rows: [{ id: 'f1' }] },
    ]);
    const service = new FeedbackService(db);

    await service.create(USER, {
      category: 'bug',
      body: 'x'.repeat(MAX_BODY + 500),
    });

    const insert = calls.find((c) => c.sql.includes('INSERT INTO feedback'));
    expect((insert!.params[4] as string).length).toBe(MAX_BODY);
  });

  it('answers 404 when the caller no longer exists', async () => {
    const { db } = dbFor([{ match: 'INSERT INTO feedback', rows: [] }]);
    const service = new FeedbackService(db);

    await expect(
      service.create(USER, { category: 'bug', body: 'hi' }),
    ).rejects.toThrow(NotFoundException);
  });

  it('every offered category is one the CHECK constraint accepts', () => {
    // The list in TypeScript and the list in 021 must not drift: a category the
    // API accepts and the table rejects is a 500 on a button press.
    expect([...FEEDBACK_CATEGORIES]).toEqual([
      'bug',
      'question',
      'praise',
      'complaint',
      'other',
    ]);
  });
});

describe('FeedbackService — the Admin inbox', () => {
  it('counts every status, including ones with no rows', async () => {
    const { db } = dbFor([
      { match: 'LIMIT $2 OFFSET $3', rows: [{ id: 'f1', status: 'new' }] },
      {
        match: 'GROUP BY status',
        rows: [
          { status: 'new', n: '3' },
          { status: 'answered', n: '2' },
        ],
      },
    ]);
    const service = new FeedbackService(db);

    const inbox = await service.inbox(ADMIN);

    expect(inbox.total).toBe(5);
    expect(inbox.counts.newCount).toBe(3);
    expect(inbox.counts.answered).toBe(2);
    // A status with no rows must read 0, not be missing — a screen that does
    // `counts.in_progress` on undefined shows "undefined waiting".
    expect(inbox.counts.inProgress).toBe(0);
    expect(inbox.counts.closed).toBe(0);
  });

  it('names the counts so none is a Dart reserved word', async () => {
    // A key called `new` becomes `new_` in the generated client (the generator
    // escapes reserved words). That is a compile-clean field nobody wants to
    // read, and it would surface in the app, not here — so it is pinned here.
    const { db } = dbFor([
      { match: 'LIMIT $2 OFFSET $3', rows: [] },
      { match: 'GROUP BY status', rows: [] },
    ]);
    const service = new FeedbackService(db);

    const inbox = await service.inbox(ADMIN);

    expect(Object.keys(inbox.counts).sort()).toEqual([
      'answered',
      'closed',
      'inProgress',
      'newCount',
    ]);
  });

  it('parses counts from text, because count() comes back as a string', async () => {
    const { db } = dbFor([
      { match: 'LIMIT $2 OFFSET $3', rows: [] },
      { match: 'GROUP BY status', rows: [{ status: 'new', n: '41' }] },
    ]);
    const service = new FeedbackService(db);

    const inbox = await service.inbox(ADMIN);

    expect(inbox.total).toBe(41);
    expect(typeof inbox.counts.newCount).toBe('number');
  });

  it('bounds the page size so one request cannot ask for everything', async () => {
    const { db, calls } = dbFor([{ match: 'LIMIT $2 OFFSET $3', rows: [] }]);
    const service = new FeedbackService(db);

    await service.inbox(ADMIN, { limit: 10_000 });

    const page = calls.find((c) => c.sql.includes('LIMIT $2 OFFSET $3'));
    expect(page!.params[1]).toBe(200);
  });

  it('never asks for a negative offset', async () => {
    const { db, calls } = dbFor([{ match: 'LIMIT $2 OFFSET $3', rows: [] }]);
    const service = new FeedbackService(db);

    await service.inbox(ADMIN, { offset: -5 });

    const page = calls.find((c) => c.sql.includes('LIMIT $2 OFFSET $3'));
    expect(page!.params[2]).toBe(0);
  });

  it('puts unhandled messages first regardless of age', async () => {
    const { db, calls } = dbFor([{ match: 'LIMIT $2 OFFSET $3', rows: [] }]);
    const service = new FeedbackService(db);

    await service.inbox(ADMIN);

    const page = calls.find((c) => c.sql.includes('LIMIT $2 OFFSET $3'));
    // A week-old unanswered message outranks one answered five minutes ago.
    expect(page!.sql).toContain("(status = 'new') DESC");
  });

  it('records who handled it and when', async () => {
    const { db, calls } = dbFor([
      { match: 'UPDATE feedback', rows: [{ id: 'f1', status: 'answered' }] },
    ]);
    const service = new FeedbackService(db);

    await service.update(ADMIN, 'f1', {
      status: 'answered',
      adminNote: 'Fixed',
    });

    const update = calls.find((c) => c.sql.includes('UPDATE feedback'));
    expect(update!.sql).toContain('handled_by = $1::uuid');
    expect(update!.sql).toContain('handled_at = now()');
    expect(update!.params[0]).toBe(ADMIN.id);
  });

  it('answers 404 for a message the caller cannot see, not 403', async () => {
    const { db } = dbFor([{ match: 'UPDATE feedback', rows: [] }]);
    const service = new FeedbackService(db);

    // RLS filtered the row; distinguishing "not yours" from "not there" would
    // confirm the message exists.
    await expect(
      service.update(ADMIN, 'f1', { status: 'closed' }),
    ).rejects.toThrow(NotFoundException);
  });

  it('refuses an unknown status before the update runs', async () => {
    const { db, calls } = dbFor([]);
    const service = new FeedbackService(db);

    await expect(
      service.update(ADMIN, 'f1', { status: 'ignored' as never }),
    ).rejects.toThrow(BadRequestException);
    expect(calls).toHaveLength(0);
  });
});

describe('FeedbackService — the feature-request log', () => {
  it('marks the caller’s own vote rather than counting votes in TypeScript', async () => {
    const { db, calls } = dbFor([
      {
        match: 'FROM feature_request f',
        rows: [{ id: 'i1', voted: true }],
      },
    ]);
    const service = new FeedbackService(db);

    const rows = await service.features(USER);

    expect(rows[0].voted).toBe(true);
    const q = calls.find((c) => c.sql.includes('FROM feature_request f'));
    expect(q!.sql).toContain('EXISTS');
    expect(q!.params[0]).toBe(USER.id);
  });

  it('orders most-wanted first, with shipped ideas last', async () => {
    const { db, calls } = dbFor([
      { match: 'FROM feature_request f', rows: [] },
    ]);
    const service = new FeedbackService(db);

    await service.features(USER);

    const q = calls.find((c) => c.sql.includes('FROM feature_request f'));
    expect(q!.sql).toContain('vote_count DESC');
    expect(q!.sql).toContain("(f.status = 'shipped') ASC");
  });

  it('records the author’s own vote when an idea is created', async () => {
    const { db, calls } = dbFor([
      { match: 'INSERT INTO feature_request', rows: [{ id: 'i1' }] },
      {
        match: 'FROM feature_request f WHERE f.id',
        rows: [{ id: 'i1', votes: 1 }],
      },
    ]);
    const service = new FeedbackService(db);

    const idea = await service.createFeature(USER, { title: 'Offline mode' });

    expect(idea.votes).toBe(1);
    const vote = calls.find((c) =>
      c.sql.includes('INSERT INTO feature_request_vote'),
    );
    // The count and the vote table must agree, or the log says the author voted
    // while the flag says they did not.
    expect(vote).toBeDefined();
    expect(vote!.params).toContain(USER.id);
  });

  it('refuses a title that is too short to mean anything', async () => {
    const { db } = dbFor([]);
    const service = new FeedbackService(db);

    await expect(service.createFeature(USER, { title: 'a' })).rejects.toThrow(
      BadRequestException,
    );
  });

  it('recomputes the count from the vote table instead of incrementing it', async () => {
    const { db, calls } = dbFor([
      { match: 'INSERT INTO feature_request_vote', rows: [] },
      {
        match: 'UPDATE feature_request f',
        rows: [{ id: 'i1', votes: 7 }],
      },
    ]);
    const service = new FeedbackService(db);

    const idea = await service.vote(USER, 'i1', 'add');

    const update = calls.find((c) =>
      c.sql.includes('UPDATE feature_request f'),
    );
    // An increment drifts on a double tap; COUNT(*) cannot.
    expect(update!.sql).toContain('SELECT count(*) FROM feature_request_vote');
    expect(idea.votes).toBe(7);
  });

  it('withdraws a vote with a delete, then recomputes', async () => {
    const { db, calls } = dbFor([
      { match: 'DELETE FROM feature_request_vote', rows: [] },
      {
        match: 'UPDATE feature_request f',
        rows: [{ id: 'i1', votes: 6 }],
      },
    ]);
    const service = new FeedbackService(db);

    const idea = await service.vote(USER, 'i1', 'remove');

    expect(
      calls.some((c) => c.sql.includes('DELETE FROM feature_request_vote')),
    ).toBe(true);
    expect(idea.votes).toBe(6);
  });

  it('refuses to mark an idea shipped without naming the release', async () => {
    const { db, calls } = dbFor([]);
    const service = new FeedbackService(db);

    // "Shipped" with no version cannot answer the only question the log exists
    // to answer: when does this reach me.
    await expect(
      service.updateFeature(ADMIN, 'i1', { status: 'shipped' }),
    ).rejects.toThrow(BadRequestException);
    expect(calls).toHaveLength(0);
  });

  it('marks an idea shipped with its release', async () => {
    const { db, calls } = dbFor([
      {
        match: 'UPDATE feature_request f',
        rows: [{ id: 'i1', shipped_in: '0.9.0' }],
      },
    ]);
    const service = new FeedbackService(db);

    const idea = await service.updateFeature(ADMIN, 'i1', {
      status: 'shipped',
      shippedIn: '0.9.0',
    });

    expect(idea.shipped_in).toBe('0.9.0');
    const update = calls.find((c) =>
      c.sql.includes('UPDATE feature_request f'),
    );
    expect(update!.sql).toContain("WHEN $2::text = 'shipped'");
  });

  it('refuses an unknown feature status', async () => {
    const { db } = dbFor([]);
    const service = new FeedbackService(db);

    await expect(
      service.updateFeature(ADMIN, 'i1', { status: 'maybe' as never }),
    ).rejects.toThrow(BadRequestException);
  });

  it('every offered status is one the CHECK constraint accepts', () => {
    expect([...FEEDBACK_STATUSES]).toEqual([
      'new',
      'in_progress',
      'answered',
      'closed',
    ]);
    expect([...FEATURE_STATUSES]).toEqual([
      'proposed',
      'planned',
      'declined',
      'shipped',
    ]);
  });
});

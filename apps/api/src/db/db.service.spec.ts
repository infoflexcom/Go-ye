import { DbService } from './db.service';

/**
 * The nesting guard in `asUser` was an instance boolean, which produced a 500 on
 * every *concurrent* request (see the decision record on that field). These tests
 * pin the two behaviours that make it correct:
 *
 *   1. two callers overlapping in time are both allowed — the load test's 20
 *      users must not collide;
 *   2. a caller that nests its own `asUser` is still refused, because that really
 *      is a bug in the caller (a second connection cannot see the first's
 *      uncommitted rows).
 *
 * No database: `pool.connect` is replaced with a stand-in that records queries,
 * so this stays a unit test and runs without the Postgres fixture.
 */
interface FakeClient {
  query: jest.Mock;
  release: jest.Mock;
}

function fakeDbService(): {
  db: DbService;
  clients: FakeClient[];
  connect: jest.Mock;
} {
  const db = new DbService();
  const clients: FakeClient[] = [];
  const connect = jest.fn(() => {
    const client: FakeClient = {
      query: jest.fn(async () => ({ rows: [], rowCount: 0 })),
      release: jest.fn(),
    };
    clients.push(client);
    return Promise.resolve(client);
  });
  // The pool is private; swapping it is the clearest way to test the guard
  // without a live server.
  (db as unknown as { pool: { connect: unknown } }).pool = { connect };
  return { db, clients, connect };
}

describe('DbService.asUser nesting guard', () => {
  it('allows two callers to overlap (the concurrent-request case)', async () => {
    const { db, connect } = fakeDbService();

    // Both are started before either finishes, which is what the bug broke.
    const [a, b] = await Promise.all([
      db.asUser('user-a', async () => {
        await new Promise((r) => setTimeout(r, 20));
        return 'a';
      }),
      db.asUser('user-b', async () => 'b'),
    ]);

    expect(a).toBe('a');
    expect(b).toBe('b');
    // Two connections, because two transactions were genuinely in flight.
    expect(connect).toHaveBeenCalledTimes(2);
  });

  it('still refuses a caller that nests its own asUser', async () => {
    const { db } = fakeDbService();

    await expect(
      db.asUser('user-a', async () => {
        await db.asUser('user-a', async () => 'inner');
      }),
    ).rejects.toThrow(/cannot be nested/);
  });

  it('clears the guard after a failure, so the next call succeeds', async () => {
    const { db } = fakeDbService();

    await expect(
      db.asUser('user-a', async () => {
        throw new Error('boom');
      }),
    ).rejects.toThrow('boom');

    // The failed request rolled back and released; a later one must not be
    // poisoned by a leaked flag.
    await expect(db.asUser('user-a', async () => 'ok')).resolves.toBe('ok');
  });

  it('sets the RLS identity inside the transaction, with LOCAL scope', async () => {
    const { db, clients } = fakeDbService();

    await db.asUser('user-a', async () => 'done');

    const sql = clients[0].query.mock.calls.map((call) => String(call[0]));
    expect(sql[0]).toMatch(/^BEGIN$/);
    // The third argument to set_config is the literal `true`, i.e. is_local:
    // the setting dies with the transaction, so a pooled connection cannot leak
    // this user's identity into the next request.
    expect(sql[1]).toMatch(/set_config\(\$1, \$2, true\)/);
    expect(clients[0].query.mock.calls[1][1]).toEqual([
      'app.user_id',
      'user-a',
    ]);
    expect(sql[sql.length - 1]).toMatch(/^COMMIT$/);
  });
});

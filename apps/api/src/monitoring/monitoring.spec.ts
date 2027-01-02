/**
 * Phase 8.2 — the parts of monitoring that can be wrong in a way nobody notices.
 *
 * The metrics exporter is a data format with rules: label syntax, bucket
 * monotonicity, one `+Inf` per series. A malformed exposition is silently dropped
 * by a scraper, which looks exactly like a server that is up and idle. The
 * operations report has the opposite failure: a status that says `ok` when the
 * database is down is worse than no report at all.
 */
import { RequestUser } from '../db/db.service';
import { MetricsService } from './metrics.service';
import { OperationsService, THRESHOLDS, worst } from './operations.service';
import { routeOf, statusOf } from './metrics.interceptor';

const ADMIN: RequestUser = {
  id: '33333333-3333-4333-8333-333333333333',
  role: 'ADMIN',
  orgUnitId: null,
};

function metrics(): MetricsService {
  return new MetricsService();
}

function dbFor(responder: (sql: string) => unknown[]): {
  db: never;
  sql: () => string[];
} {
  const seen: string[] = [];
  const tx = {
    query: async (sql: string) => {
      seen.push(sql);
      return { rows: responder(sql) };
    },
  };
  const db = {
    query: async (sql: string) => {
      seen.push(sql);
      return responder(sql);
    },
    schemaReady: async () => true,
    asUser: (_id: string, fn: (c: unknown) => Promise<unknown>) => fn(tx),
  } as never;
  return { db, sql: () => seen };
}

describe('MetricsService', () => {
  it('counts requests and splits 5xx from 4xx', () => {
    const m = metrics();
    m.observe('/converts', 'GET', 200, 0.01);
    m.observe('/converts', 'GET', 404, 0.01);
    m.observe('/converts', 'GET', 500, 0.01);
    const [stats] = m.snapshot();
    expect(stats.count).toBe(3);
    // A 404 is the caller's mistake, not ours; counting it as an error makes the
    // error rate meaningless.
    expect(stats.errors).toBe(1);
  });

  it('puts each observation in a cumulative bucket', () => {
    const m = metrics();
    m.observe('/x', 'GET', 200, 0.003); // bucket 0.005
    m.observe('/x', 'GET', 200, 0.2); // bucket 0.25
    const [stats] = m.snapshot();
    // Cumulative: the 0.003 request is also counted in every larger bucket.
    expect(stats.buckets[0]).toBe(1);
    expect(stats.buckets[1]).toBe(1);
    expect(stats.buckets[4]).toBe(1); // 0.1 — still only the fast one
    expect(stats.buckets[5]).toBe(2); // 0.25 — both
  });

  it('derives a p95 without inventing a tail', () => {
    const m = metrics();
    for (let i = 0; i < 100; i += 1) {
      m.observe('/x', 'GET', 200, i < 95 ? 0.02 : 3);
    }
    // 0.02s falls in the 0.025 bucket (the first bound at or above it), and 95
    // observations reach the 95th percentile exactly, so p95 is 0.025. p99
    // reaches into the slow tail, which is the whole reason for having one.
    expect(m.quantile('/x', 'GET', 0.95)).toBe(0.025);
    expect(m.quantile('/x', 'GET', 0.99)).toBe(5);
    expect(m.quantile('/nope', 'GET', 0.95)).toBeNull();
  });

  it('writes an exposition a scraper can parse', () => {
    const m = metrics();
    m.observe('/converts/:id', 'GET', 200, 0.01);
    m.observe('/converts/:id', 'GET', 500, 0.7);
    const text = m.toPrometheus();

    // Every series needs a TYPE line and a HELP line before it.
    expect(text).toContain('# TYPE goye_request_duration_seconds histogram');
    expect(text).toContain('# HELP goye_request_errors_total');
    // One `+Inf` bucket per series, equal to the count.
    const plusInf = text.match(/le="\+Inf"\} (\d+)/g) ?? [];
    expect(plusInf).toHaveLength(1);
    expect(plusInf[0]).toBe('le="+Inf"} 2');
    // The label carries the pattern, not a filled-in URL.
    expect(text).toContain('route="/converts/:id"');
    expect(text).toContain(
      'goye_request_errors_total{route="/converts/:id",method="GET"} 1',
    );
    // Every value is a number Prometheus accepts (no `Infinity`, no `NaN`).
    for (const line of text.split('\n')) {
      if (!line || line.startsWith('#')) continue;
      const value = line.split(' ').pop();
      // A line whose value is not a number is a scrape failure.
      if (!Number.isFinite(Number(value))) {
        throw new Error(`not a number: ${line}`);
      }
    }
  });

  it('escapes quotes in a label rather than breaking the document', () => {
    const m = metrics();
    m.observe('/odd/"quoted"/path', 'GET', 200, 0.01);
    const text = m.toPrometheus();
    // An unescaped quote ends the label value early and the scrape fails.
    expect(text).toContain('route="/odd/\\"quoted\\"/path"');
  });

  it('keeps cardinality bounded for unmatched requests', () => {
    // The memory-leak failure: labelling by URL creates a series per record.
    expect(routeOf({ route: { path: '/converts/:id' } })).toBe('/converts/:id');
    expect(routeOf({})).toBe('<unmatched>');
    expect(routeOf({ route: {} })).toBe('<unmatched>');
  });

  it('reads the status off an exception the way the error counter needs', () => {
    expect(statusOf({ getStatus: () => 409 })).toBe(409);
    expect(statusOf({ status: 422 })).toBe(422);
    expect(statusOf(new Error('boom'))).toBe(500);
  });
});

describe('OperationsService database section', () => {
  const service = (responder: (sql: string) => unknown[]) => {
    const { db } = dbFor(responder);
    return new OperationsService(db, {} as never);
  };

  it('says critical when the database is not reachable', async () => {
    const svc = new OperationsService(
      {
        query: async () => {
          throw new Error('connect ECONNREFUSED');
        },
        schemaReady: async () => false,
        asUser: async () => [],
      } as never,
      {} as never,
    );
    const health = await svc.database();
    expect(health.reachable).toBe(false);
    expect(health.status).toBe('critical');
    // Null rather than 0: no latency was measured, and 0ms would read as fast.
    expect(health.latencyMs).toBeNull();
  });

  it('is ok on a healthy database', async () => {
    const svc = service((sql) => {
      if (sql.includes('pg_class'))
        return [{ table: 'followup_logs', rows: '1000' }];
      if (sql.includes('pg_stat_activity')) return [{ age: '12' }];
      return [];
    });
    const health = await svc.database();
    expect(health.status).toBe('ok');
    expect(health.largest).toEqual({ table: 'followup_logs', rows: 1000 });
    expect(health.oldestTransactionAgeSeconds).toBe(12);
  });

  it('warns on a long transaction, because that is what stalls vacuum', async () => {
    const svc = service((sql) => {
      if (sql.includes('pg_stat_activity')) {
        return [{ age: String(THRESHOLDS.transactionWarnSeconds + 60) }];
      }
      return [];
    });
    const health = await svc.database();
    expect(health.status).toBe('warn');
  });

  it('survives a role that cannot read pg_class', async () => {
    // A restricted role is not an unhealthy database; the section must not throw.
    const svc = new OperationsService(
      {
        query: async (sql: string) => {
          if (sql.includes('pg_class')) throw new Error('permission denied');
          return [{ age: '1' }];
        },
        schemaReady: async () => true,
        asUser: async () => [],
      } as never,
      {} as never,
    );
    const health = await svc.database();
    expect(health.reachable).toBe(true);
    expect(health.largest).toBeNull();
    expect(health.status).toBe('ok');
  });
});

describe('OperationsService queue section', () => {
  it('measures conflicts as a share of accepted syncs', async () => {
    const svc = new OperationsService(
      {
        asUser: (_id: string, fn: (c: unknown) => Promise<unknown>) =>
          fn({
            query: async () => [
              { accepted: '200', conflicts: '30', oldest_minutes: '12.8' },
            ],
          }),
      } as never,
      {} as never,
    );
    const q = await svc.queue(ADMIN, 24);
    expect(q.accepted).toBe(200);
    expect(q.conflicts).toBe(30);
    expect(q.conflictPct).toBe(15);
    expect(q.oldestConflictMinutes).toBe(13);
    // 15% is between warn and critical, so a report that says "warn" is right.
    expect(q.status).toBe('warn');
  });

  it('does not divide by zero when nothing has synced', async () => {
    const svc = new OperationsService(
      {
        asUser: (_id: string, fn: (c: unknown) => Promise<unknown>) =>
          fn({
            query: async () => [
              { accepted: '0', conflicts: '0', oldest_minutes: null },
            ],
          }),
      } as never,
      {} as never,
    );
    const q = await svc.queue(ADMIN, 24);
    expect(q.conflictPct).toBe(0);
    expect(q.status).toBe('ok');
  });

  it('reports the queue as unknown, not as healthy, when the query fails', async () => {
    const svc = new OperationsService(
      {
        asUser: async () => {
          throw new Error('relation does not exist');
        },
      } as never,
      {} as never,
    );
    const q = await svc.queue(ADMIN, 24);
    // `ok` here would be a lie a dashboard would show in green.
    expect(q.status).toBe('warn');
  });

  it('clamps a nonsense window rather than querying forever', async () => {
    let seen: unknown[] = [];
    const svc = new OperationsService(
      {
        asUser: (_id: string, fn: (c: unknown) => Promise<unknown>) =>
          fn({
            query: async (_sql: string, params: unknown[]) => {
              seen = params;
              return [{ accepted: '0', conflicts: '0', oldest_minutes: null }];
            },
          }),
      } as never,
      {} as never,
    );
    await svc.queue(ADMIN, 100000);
    expect(seen[0]).toBe(720);
  });
});

describe('OperationsService cost monitor', () => {
  const quota = (rows: unknown[], caps: Record<string, number>) =>
    ({
      rows: async () => rows,
      capFor: (channel: string) => caps[channel] ?? 0,
    }) as never;

  it('flags a channel already refusing messages as critical', async () => {
    // Rejections mean the budget is being hit, not approached — whatever the
    // percentage says.
    const svc = new OperationsService(
      {} as never,
      quota(
        [
          {
            channel: 'sms',
            kind: 'otp',
            month: '2026-12',
            used: 100,
            rejected: 5,
          },
        ],
        { sms: 2000, whatsapp: 500, push: 20000, email: 5000 },
      ),
    );
    const cost = await svc.cost();
    const sms = cost.channels.find((c) => c.channel === 'sms')!;
    expect(sms.rejected).toBe(5);
    expect(sms.status).toBe('critical');
  });

  it('warns before the cap is reached', async () => {
    const svc = new OperationsService(
      {} as never,
      quota(
        [
          {
            channel: 'sms',
            kind: 'otp',
            month: '2026-12',
            used: 1700,
            rejected: 0,
          },
        ],
        { sms: 2000, whatsapp: 500, push: 20000, email: 5000 },
      ),
    );
    const cost = await svc.cost();
    const sms = cost.channels.find((c) => c.channel === 'sms')!;
    expect(sms.usedPct).toBe(85);
    expect(sms.status).toBe('warn');
  });

  it('projects exhaustion from the pace, so the same spend means two things', async () => {
    // Pin the 9th: this assertion is about pace, not the calendar. On the
    // 30th the same 1800/2000 pace honestly projects past month-end, so the
    // service correctly returns null and a date-dependent test would fail.
    jest.useFakeTimers();
    jest.setSystemTime(new Date(Date.UTC(2026, 11, 9)));
    try {
      // 1800 of 2000 is 90% whenever it happens. The projection is what tells a
      // budget-holder whether that is the month ending or the budget failing.
      const svc = new OperationsService(
        {} as never,
        quota(
          [
            {
              channel: 'sms',
              kind: 'otp',
              month: '2026-12',
              used: 1800,
              rejected: 0,
            },
          ],
          { sms: 2000, whatsapp: 500, push: 20000, email: 5000 },
        ),
      );
      const cost = await svc.cost();
      const sms = cost.channels.find((c) => c.channel === 'sms')!;
      const today = new Date().getUTCDate();
      // At this pace (1800 / 9 = 200 a day) the last 200 run out the next day.
      expect(sms.projectedExhaustionDay).not.toBeNull();
      expect(sms.projectedExhaustionDay!).toBeGreaterThanOrEqual(today);
      const daysInMonth = new Date(
        Date.UTC(new Date().getUTCFullYear(), new Date().getUTCMonth() + 1, 0),
      ).getUTCDate();
      expect(sms.projectedExhaustionDay!).toBeLessThanOrEqual(daysInMonth);
      expect(sms.projectedExhaustionDay).toBe(10);
    } finally {
      jest.useRealTimers();
    }
  });

  it('gives no exhaustion day when the remaining budget outlasts the month', async () => {
    // 100 spent by the 9th is 11 a day; 1900 more lasts well past the 31st. The
    // honest answer is "it will not run out this month", not a date beyond it.
    // The clock is pinned to the 9th: the service reads today's date, and the
    // test must not pass on one day of the month and fail on the others.
    jest.useFakeTimers();
    jest.setSystemTime(new Date(Date.UTC(2026, 11, 9)));
    try {
      const svc = new OperationsService(
        {} as never,
        quota(
          [
            {
              channel: 'sms',
              kind: 'otp',
              month: '2026-12',
              used: 100,
              rejected: 0,
            },
          ],
          { sms: 2000, whatsapp: 500, push: 20000, email: 5000 },
        ),
      );
      const cost = await svc.cost();
      const sms = cost.channels.find((c) => c.channel === 'sms')!;
      expect(sms.projectedExhaustionDay).toBeNull();
      expect(sms.status).toBe('ok');
    } finally {
      jest.useRealTimers();
    }
  });

  it('gives no projection when nothing has been spent', async () => {
    const svc = new OperationsService(
      {} as never,
      quota([], { sms: 2000, whatsapp: 500, push: 20000, email: 5000 }),
    );
    const cost = await svc.cost();
    // A projection from zero spend is infinity, not a date.
    expect(cost.channels.every((c) => c.projectedExhaustionDay === null)).toBe(
      true,
    );
    expect(cost.status).toBe('ok');
  });

  it('lists every capped channel even when it has no rows', async () => {
    const svc = new OperationsService(
      {} as never,
      quota([], { sms: 2000, whatsapp: 500, push: 20000, email: 5000 }),
    );
    const cost = await svc.cost();
    expect(cost.channels.map((c) => c.channel)).toEqual([
      'sms',
      'whatsapp',
      'push',
      'email',
    ]);
  });
});

describe('the report as a whole', () => {
  it('takes the worst status, so one bad section cannot hide', () => {
    expect(worst('ok', 'warn', 'ok')).toBe('warn');
    expect(worst('ok', 'critical', 'warn')).toBe('critical');
    expect(worst('ok', 'ok')).toBe('ok');
  });

  it('surfaces the worst section in the top-level status', async () => {
    const svc = new OperationsService(
      {
        query: async () => {
          throw new Error('down');
        },
        schemaReady: async () => false,
        asUser: async () => {
          throw new Error('down');
        },
      } as never,
      { rows: async () => [], capFor: () => 100 } as never,
    );
    const report = await svc.report(ADMIN);
    expect(report.database.status).toBe('critical');
    expect(report.status).toBe('critical');
  });
});

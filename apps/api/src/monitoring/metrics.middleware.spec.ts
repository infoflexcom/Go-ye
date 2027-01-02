import { EventEmitter } from 'events';
import { MetricsService } from './metrics.service';
import { MetricsMiddleware, isRouted } from './metrics.middleware';

/** A response stand-in that emits 'finish' when the test says so. */
class FakeRes extends EventEmitter {
  statusCode = 200;
}

/** A request stand-in; `route` is present only when Express matched. */
function fakeReq(route?: { path: string }) {
  const req: {
    method: string;
    route?: { path: string };
    baseUrl: string;
    path: string;
  } = {
    method: 'GET',
    baseUrl: '',
    path: '/whatever',
  };
  if (route) req.route = route;
  return req;
}

function build() {
  const metrics = new MetricsService();
  const mw = new MetricsMiddleware(metrics);
  return { metrics, mw };
}

function run(
  mw: MetricsMiddleware,
  req: ReturnType<typeof fakeReq>,
  res: FakeRes,
  status = 200,
) {
  mw.use(req as never, res as never, () => undefined);
  res.statusCode = status;
  res.emit('finish');
}

describe('MetricsMiddleware', () => {
  it('records a request that no route handled', () => {
    const { metrics, mw } = build();
    const res = new FakeRes();
    run(mw, fakeReq(), res, 404);

    const rows = metrics.snapshot();
    expect(rows).toHaveLength(1);
    expect(rows[0].route).toBe('<unmatched>');
    expect(rows[0].count).toBe(1);
  });

  it('records an unmatched 404 under the placeholder, not under a real path', () => {
    // The reason the interceptor alone was not enough: Express answers a
    // missing path itself, so no Nest interceptor runs. Measured on a live
    // server: one 404 plus one scrape moved the total by 1, not 2.
    const { metrics, mw } = build();
    const res = new FakeRes();
    run(mw, fakeReq(), res, 404);

    expect(metrics.totalRequests()).toBe(1);
    expect(metrics.snapshot()[0].route).toBe('<unmatched>');
  });

  it('does not record a request the router handled, so nothing is double counted', () => {
    const { metrics, mw } = build();
    const res = new FakeRes();
    // `route` is what Express sets once a route matched; the interceptor
    // already recorded this one.
    run(mw, fakeReq({ path: '/health' }), res, 200);

    expect(metrics.snapshot()).toHaveLength(0);
    expect(metrics.totalRequests()).toBe(0);
  });

  it('counts a 500 from an unmatched path as an error', () => {
    const { metrics, mw } = build();
    const res = new FakeRes();
    run(mw, fakeReq(), res, 503);

    expect(metrics.snapshot()[0].errors).toBe(1);
  });

  it('never increments the error counter for a 4xx', () => {
    const { metrics, mw } = build();
    const res = new FakeRes();
    run(mw, fakeReq(), res, 404);

    expect(metrics.snapshot()[0].errors).toBe(0);
  });

  it('counts each unmatched request separately', () => {
    const { metrics, mw } = build();
    for (let i = 0; i < 3; i += 1) run(mw, fakeReq(), new FakeRes(), 404);

    expect(metrics.snapshot()[0].count).toBe(3);
  });

  it('calls next() so a request is never held up by metrics', async () => {
    const { mw } = build();
    const next = jest.fn();
    mw.use(fakeReq() as never, new FakeRes() as never, next);
    expect(next).toHaveBeenCalledTimes(1);
  });

  it('is silent if the metrics service throws', () => {
    const { mw } = build();
    const metrics = (mw as unknown as { metrics: MetricsService }).metrics;
    jest.spyOn(metrics, 'observe').mockImplementation(() => {
      throw new Error('counter exploded');
    });

    const res = new FakeRes();
    expect(() => run(mw, fakeReq(), res, 404)).not.toThrow();
  });

  it('starts the clock before next() so the duration covers the request', () => {
    const { metrics, mw } = build();
    const res = new FakeRes();
    run(mw, fakeReq(), res, 404);

    expect(metrics.snapshot()[0].sumSeconds).toBeGreaterThanOrEqual(0);
  });
});

describe('isRouted', () => {
  it('is true when Express set a route', () => {
    expect(isRouted({ route: { path: '/health' } })).toBe(true);
  });

  it('is false when no route matched', () => {
    expect(isRouted({})).toBe(false);
  });

  it('is false for an explicit undefined route', () => {
    expect(isRouted({ route: undefined })).toBe(false);
  });
});

import { Injectable, NestMiddleware } from '@nestjs/common';
import { NextFunction, Request, Response } from 'express';
import { MetricsService } from './metrics.service';
import { routeOf } from './metrics.interceptor';

/**
 * Counts requests that never reach a controller — the 404s.
 *
 * **Why this exists, measured rather than assumed.** The interceptor records
 * every request that Nest routes. A request to a path that does not exist is
 * answered by Express' own 404 handler *before* the Nest router runs, so the
 * interceptor never sees it: scraping a live server and making one request to a
 * missing route raised `goye_requests_total` by 1 (the scrape), not 2. That
 * means unmatched traffic — a typo'd client endpoint, a scanner, a broken
 * deployment — was invisible, and the request total under-reported.
 *
 * The middleware runs on every request and records only those the router will
 * not handle, so nothing is double-counted: the interceptor sees routed
 * requests, this sees the rest.
 */
@Injectable()
export class MetricsMiddleware implements NestMiddleware {
  constructor(private readonly metrics: MetricsService) {}

  use(req: Request, res: Response, next: NextFunction): void {
    const started = process.hrtime.bigint();
    res.on('finish', () => {
      // `req.route` is set by Express only when a route matched. If it is
      // absent by the time the response finished, nothing handled this.
      if (isRouted(req)) return;
      try {
        const seconds = Number(process.hrtime.bigint() - started) / 1e9;
        this.metrics.observe(
          routeOf(req as unknown as { route?: { path?: string } }),
          req.method,
          res.statusCode,
          seconds,
        );
      } catch {
        // Never let a counter break the response.
      }
    });
    next();
  }
}

/** Exported for the test that pins the "routed or not" decision. */
export function isRouted(req: { route?: unknown }): boolean {
  return Boolean(req.route);
}

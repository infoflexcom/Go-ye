import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { Observable, tap } from 'rxjs';
import { MetricsService } from './metrics.service';

/**
 * Times every request and records its outcome.
 *
 * Two details that matter more than they look:
 *
 *  1. **The route label is the pattern, not the URL.** Nest puts the matched
 *     path on the request (`/converts/:id`); `request.url` is the filled-in one
 *     (`/converts/8f3a…`). Labelling with the URL would create a new counter per
 *     record — unbounded memory, and a metrics page nobody can read.
 *
 *  2. **`tap` with an error branch, not `finalize` alone.** A failed request must
 *     still be counted, and `finalize` cannot see the status. Errors are recorded
 *     as 500 unless the exception carries its own status, which is what an
 *     `HttpException` does.
 *
 * The interceptor never throws: an observation that fails would turn a good
 * response into a bad one, and a metrics bug must not be an outage.
 */
@Injectable()
export class MetricsInterceptor implements NestInterceptor {
  constructor(private readonly metrics: MetricsService) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    if (context.getType() !== 'http') return next.handle();
    const started = process.hrtime.bigint();
    const http = context.switchToHttp();
    const request = http.getRequest<{
      method?: string;
      route?: { path?: string };
      url?: string;
    }>();

    const method = request.method ?? 'GET';
    const route = routeOf(request);

    const record = (status: number): void => {
      try {
        const seconds = Number(process.hrtime.bigint() - started) / 1e9;
        this.metrics.observe(route, method, status, seconds);
      } catch {
        // Recording is best-effort; a broken counter must not fail the request.
      }
    };

    return next.handle().pipe(
      tap({
        next: () =>
          record(http.getResponse<{ statusCode?: number }>().statusCode ?? 200),
        error: (error: unknown) => record(statusOf(error)),
      }),
    );
  }
}

/**
 * The matched route pattern, falling back to a marker rather than the URL.
 *
 * An unmatched request (404) has no route; labelling it `<unmatched>` keeps the
 * cardinality bounded, which is the whole reason this function exists.
 */
export function routeOf(request: { route?: { path?: string } }): string {
  const path = request.route?.path;
  return typeof path === 'string' && path.length > 0 ? path : '<unmatched>';
}

/** The HTTP status an exception will produce, for the error counter. */
export function statusOf(error: unknown): number {
  const status = (error as { getStatus?: () => number })?.getStatus?.();
  if (typeof status === 'number') return status;
  const direct = (error as { status?: number })?.status;
  if (typeof direct === 'number') return direct;
  return 500;
}

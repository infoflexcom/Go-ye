import { Injectable } from '@nestjs/common';

/**
 * Phase 8.2 — request latency and error counters, in process.
 *
 * **Why in process and not in a metrics store.** The brief asks for latency and
 * error dashboards. Prometheus and Grafana are the usual answer and neither can
 * be installed here (no image registry access, no package installs); a `/metrics`
 * endpoint in the Prometheus text format is the part a dashboard actually needs,
 * and a store can be added in front of it later without changing the API. What is
 * *not* claimed: this is per-instance, and a restart resets it. That is a real
 * limitation of the design, recorded as A-30 rather than papered over.
 *
 * **Why fixed buckets instead of an average.** An average latency hides the thing
 * worth knowing: a fast median with a slow tail is a bad experience, and a mean
 * cannot show it. Every request lands in a labelled bucket, so p95 is derived
 * rather than approximated.
 *
 * **Why bounded.** Routes are labelled by their *pattern*, not their filled-in
 * URL — `/converts/:id`, never `/converts/8f3a…`. Otherwise every record creates
 * a new time series and the counter map grows without limit, which on a
 * long-running process is a memory leak that looks like a feature.
 */

/** Prometheus' own default buckets, in seconds. Fine for an API. */
export const LATENCY_BUCKETS = <const>[
  0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5, 5, 10,
];

export interface RouteStats {
  route: string;
  method: string;
  /** Total requests seen, including failures. */
  count: number;
  /** Responses with status >= 500 — the ones that mean "we broke", not "you asked wrong". */
  errors: number;
  /** Cumulative counts per upper bucket bound, plus `+Inf` as the last entry. */
  buckets: number[];
  /** Sum of observed seconds, for a mean. */
  sumSeconds: number;
}

@Injectable()
export class MetricsService {
  private readonly routes = new Map<string, RouteStats>();
  private readonly startedAt = Date.now();
  private total = 0;

  /** Records one completed request. */
  observe(
    route: string,
    method: string,
    statusCode: number,
    seconds: number,
  ): void {
    this.total += 1;
    const key = `${method} ${route}`;
    let stats = this.routes.get(key);
    if (!stats) {
      stats = {
        route,
        method,
        count: 0,
        errors: 0,
        buckets: new Array<number>(LATENCY_BUCKETS.length).fill(0),
        sumSeconds: 0,
      };
      this.routes.set(key, stats);
    }
    stats.count += 1;
    if (statusCode >= 500) stats.errors += 1;
    stats.sumSeconds += seconds;
    for (let i = 0; i < LATENCY_BUCKETS.length; i += 1) {
      if (seconds <= LATENCY_BUCKETS[i]) stats.buckets[i] += 1;
    }
  }

  /** Uptime in seconds, for the metrics document's own age. */
  uptimeSeconds(): number {
    return Math.round((Date.now() - this.startedAt) / 1000);
  }

  totalRequests(): number {
    return this.total;
  }

  /** A snapshot, sorted by route so the output is stable between scrapes. */
  snapshot(): RouteStats[] {
    return [...this.routes.values()]
      .map((s) => ({ ...s, buckets: [...s.buckets] }))
      .sort((a, b) =>
        `${a.method} ${a.route}`.localeCompare(`${b.method} ${b.route}`),
      );
  }

  /** Resets the counters. Used by tests; not exposed over HTTP. */
  reset(): void {
    this.routes.clear();
    this.total = 0;
  }

  /**
   * The p-quantile of observed latency, in seconds, from the buckets.
   *
   * Bucket interpolation, which is what every Prometheus `histogram_quantile`
   * does: the result is accurate to the bucket width, and the last bucket is
   * open-ended so a p99 above 10s is reported as 10s. Returning the *upper*
   * bound rather than a guess is the honest choice — an interpolated tail beyond
   * the last bucket is invented.
   */
  quantile(route: string, method: string, p: number): number | null {
    const stats = this.routes.get(`${method} ${route}`);
    if (!stats || stats.count === 0) return null;
    const target = p * stats.count;
    for (let i = 0; i < stats.buckets.length; i += 1) {
      if (stats.buckets[i] >= target) return LATENCY_BUCKETS[i];
    }
    return LATENCY_BUCKETS[LATENCY_BUCKETS.length - 1];
  }

  /**
   * The whole snapshot as Prometheus text exposition format.
   *
   * Deliberately the plain format rather than OpenMetrics: it is what every
   * scraper and `curl | grep` reads, and there is nothing here that needs
   * exemplars.
   */
  toPrometheus(): string {
    const lines: string[] = [];
    lines.push('# HELP goye_up 1 while the API process is up.');
    lines.push('# TYPE goye_up gauge');
    lines.push('goye_up 1');
    lines.push(
      '# HELP goye_uptime_seconds Seconds since this process started.',
    );
    lines.push('# TYPE goye_uptime_seconds gauge');
    lines.push(`goye_uptime_seconds ${this.uptimeSeconds()}`);
    lines.push('# HELP goye_requests_total Requests handled since start.');
    lines.push('# TYPE goye_requests_total counter');
    lines.push(`goye_requests_total ${this.total}`);
    lines.push(
      '# HELP goye_request_duration_seconds Request latency, by route and method.',
    );
    lines.push('# TYPE goye_request_duration_seconds histogram');

    for (const s of this.snapshot()) {
      const label = `route="${escapeLabel(s.route)}",method="${escapeLabel(s.method)}"`;
      for (let i = 0; i < LATENCY_BUCKETS.length; i += 1) {
        lines.push(
          `goye_request_duration_seconds_bucket{${label},le="${LATENCY_BUCKETS[i]}"} ${s.buckets[i]}`,
        );
      }
      lines.push(
        `goye_request_duration_seconds_bucket{${label},le="+Inf"} ${s.count}`,
      );
      lines.push(`goye_request_duration_seconds_sum{${label}} ${s.sumSeconds}`);
      lines.push(`goye_request_duration_seconds_count{${label}} ${s.count}`);
    }

    lines.push(
      '# HELP goye_request_errors_total Responses with status 500 or above.',
    );
    lines.push('# TYPE goye_request_errors_total counter');
    for (const s of this.snapshot()) {
      lines.push(
        `goye_request_errors_total{route="${escapeLabel(s.route)}",method="${escapeLabel(s.method)}"} ${s.errors}`,
      );
    }
    return `${lines.join('\n')}\n`;
  }
}

/** Prometheus label values need backslashes, quotes and newlines escaped. */
function escapeLabel(value: string): string {
  return value
    .replace(/\\/g, '\\\\')
    .replace(/"/g, '\\"')
    .replace(/\n/g, '\\n');
}

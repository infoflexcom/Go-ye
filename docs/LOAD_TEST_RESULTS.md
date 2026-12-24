# Load test results

**The 10,000-user figure in the brief has not been met. Two smaller profiles have
been measured, and the 10,000-user run was attempted and failed. This document
records all three honestly and says what would settle the question.**

Every number below came from a run that was executed. Where a run failed, the
failure is here with its cause. Nothing in this file is estimated.

---

## What was run, and where

| | |
|---|---|
| Date | 2026-12-10 |
| Target | `http://127.0.0.1:3000` — the API on the build machine, **not** a deployed production instance |
| Machine | 2 vCPU, 3.8 GiB RAM, Linux 6.1.158 |
| Node | v22.22.3 |
| Database | PostgreSQL 18.6, same machine, Unix socket |
| Fixture | **1,000,252 converts / 500,252 members** (`npm run db:seed:scale`) — the brief's row counts |
| Harness | `apps/api/src/db/scripts/load-test.ts` via `./tools/load-test.sh` |
| Budget | p95 ≤ 2,000 ms per scenario |

The row counts were real, which matters more than it sounds: the spec's workload is
1M converts behind 500k members, and the queries are what make it slow. A load test
against an empty fixture measures the fixture.

---

## Profile 100 — PASSED

`./tools/load-test.sh 100` — 100 users, 60 s, warm-up excluded.

| scenario | n | p50 | p95 | p99 | max | |
|---|---:|---:|---:|---:|---:|---|
| dashboard/parish | 6293 | 104 | 173 | 215 | 372 | PASS |
| dashboard/zone | 2289 | 104 | 171 | 213 | 351 | PASS |
| dashboard/area | 2100 | 105 | 169 | 222 | 352 | PASS |
| dashboard/region | 2285 | 104 | 172 | 223 | 366 | PASS |
| dashboard/province | 2280 | 104 | 171 | 217 | 355 | PASS |
| dashboard/country | 2283 | 104 | 169 | 212 | 364 | PASS |
| children/parish | 6293 | 104 | 171 | 212 | 358 | PASS |
| children/zone | 2289 | 104 | 172 | 219 | 343 | PASS |
| children/area | 2100 | 104 | 173 | 215 | 347 | PASS |
| children/region | 2285 | 104 | 168 | 212 | 303 | PASS |
| children/province | 2280 | 104 | 170 | 211 | 351 | PASS |
| children/country | 2283 | 104 | 170 | 216 | 355 | PASS |

29,046 measured requests, zero non-2xx. p95 ≈ **173 ms** at the worst scenario, about
**11× inside** the 2 s budget.

---

## Profile 1,000 — PASSED, with little room

`./tools/load-test.sh 1000` — 1,000 users, 120 s.

| scenario | n | p50 | p95 | p99 | max | |
|---|---:|---:|---:|---:|---:|---|
| dashboard/parish | 13450 | 1618 | 1881 | 2001 | 2853 | PASS |
| dashboard/zone | 4482 | 1617 | 1881 | 2007 | 2849 | PASS |
| dashboard/area | 4476 | 1617 | 1883 | 2159 | 2822 | PASS |
| dashboard/region | 4483 | 1619 | 1880 | 1963 | 2874 | PASS |
| dashboard/province | 4479 | 1616 | 1884 | 2069 | 2875 | PASS |
| dashboard/country | 4479 | 1619 | 1881 | 2030 | 2861 | PASS |
| children/parish | 13450 | 1614 | 1877 | 1938 | 2990 | PASS |
| children/zone | 4482 | 1610 | 1880 | 1938 | 2987 | PASS |
| children/area | 4476 | 1617 | 1881 | 1943 | 2997 | PASS |
| children/region | 4483 | 1612 | 1882 | 1942 | 2891 | PASS |
| children/province | 4479 | 1612 | 1876 | 1940 | 2971 | PASS |
| children/country | 4479 | 1614 | 1877 | 1938 | 2987 | PASS |

65,900 requests, zero non-2xx. **But read the p50: 1.6 s.** At a thousand users the
typical request already takes 1.6 s, and p95 lands 60 ms under the budget. This is a
pass that says "the machine is nearly full", not "there is headroom". A single busy
neighbour on this box would flip it.

---

## Profile 10,000 — FAILED

`./tools/load-test.sh 10000 --duration=60` — the brief's figure, attempted on the
build machine because that was the largest instance available.

| scenario | n | p50 | p95 | p99 | max | |
|---|---:|---:|---:|---:|---:|---|
| dashboard/parish | 8771 | 16132 | 19456 | 23912 | 24043 | SLOW |
| dashboard/country | 2929 | 16133 | 19455 | 23898 | 24042 | SLOW |
| children/parish | 8771 | 13763 | 18659 | 19968 | 21884 | SLOW |
| children/country | 2929 | 13795 | 18646 | 19963 | 20058 | SLOW |
| *(all 12 scenarios SLOW; every p95 between 18.6 s and 19.5 s)* | | | | | | |

Plus **12 distinct `500` failures**, ~20,000 requests in total, e.g.
`dashboard/parish 500 ×5292 on GET /dashboards/me`.

### The cause, from the server log, not from inference

Every 500 is the same error:

```
DatabaseErrorFilter  timeout exceeded when trying to connect
  at pg-pool/index.js:45
  at DbService.asUser (src/db/db.service.ts:138)
```

That is **connection-pool exhaustion**: 10,000 concurrent users each need a pooled
connection for the few milliseconds of each query, and the pool was configured for a
single process. Requests queue, `connectionTimeoutMillis` elapses, and the request
returns 500 rather than hanging forever.

### What this does and does not prove

- **Does not prove** that 10,000 users cannot be served. It proves one 2-vCPU process
  with one pool cannot, which was never in doubt.
- **Does prove** that the 10,000-user figure is not yet met, and that the first
  ceiling hit is pool sizing rather than query time — the queries themselves answer
  in ~170 ms at 100 users on the same 1M rows.
- **The 16 s p50 is queueing, not slow SQL.** The same scenario is 104 ms when the
  queue is empty.

### The consequence for deployment

The 10,000-user target needs horizontal scale-out (several API processes behind a
load balancer, each with its own pool) and a Postgres instance with `max_connections`
to match — or PgBouncer in front. That is a deployment and sizing decision with a
price, so it belongs to the owner, and it is written up as item 2 of
`docs/OWNER_ACTIONS.md`.

---

## How to reproduce

```bash
# On a machine with the fixture seeded (or against a deployed instance):
./tools/load-test.sh 100
./tools/load-test.sh 1000
./tools/load-test.sh 10000          # needs a bigger box, or a deployed target
GOYE_TARGET=https://api.staging.goye.ng ./tools/load-test.sh 10000
```

The runner prints the profile name, the user count actually used, whether that is
the spec's figure, the host, the CPU count and the row counts next to the latency
table. A p95 with no machine beside it is not evidence, so the script makes it
impossible to quote one without the other.

---

## The one number that would settle it

A `10,000`-profile run against a **deployed** instance, green, with the deployment's
own CPU count and row counts printed beside it. Until that exists, the correct
statement is:

> p95 of 173 ms at 100 users and 1.9 s at 1,000 users, measured on 1M real rows on a
> 2-vCPU box; 10,000 users is unproven, and the first limit observed is API-side
> connection-pool sizing.

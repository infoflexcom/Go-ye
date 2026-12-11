# Phase 8 demo — monitoring & continuous improvement

Phase 8 is the phase that answers "how would we know?" — the numbers the Directorate
reports to the Board, the operating picture for whoever runs the system, a way for
users to tell us what is wrong, and the documents that let someone else take over.

Every command below was run in this repository; where a figure appears it is what the
command returned. Where something could not be run here, the sentence says so.

---

## 1. What shipped, by task

| Task | Deliverable | Where |
|---|---|---|
| **8.1** KPI dashboard for Admin/Directorate | `GET /kpis/report`, `GET /kpis/report/export?format=csv\|xlsx`, the `/admin/kpi` screen | `apps/api/src/kpis/`, `lib/features/admin/kpi_report_screen.dart`, `docs/KPI_DEFINITIONS.md` |
| **8.2** Operational monitoring | `GET /metrics` (Prometheus text), `GET /operations` (graded database/queue/spend report) | `apps/api/src/monitoring/` |
| **8.3** Feedback, feature requests, release cadence | `POST /feedback` + inbox, `/feature-requests` + votes, three screens, `docs/RELEASES.md`, `CHANGELOG.md` | `apps/api/src/feedback/`, `lib/features/feedback/`, `021_feedback.sql` |
| **8.4** Maintenance runbook | Backups, restores, key rotation, dependencies, new country, new parish, data removal, audit checklist | `docs/MAINTENANCE.md` |
| **8.5** System Bible | Architecture, data model, hierarchy rule, every module, credential locations, per-platform builds | `docs/SYSTEM_BIBLE.md` |
| **8.6** Final report | Every proposal feature mapped to where it was delivered, with evidence | `docs/FINAL_REPORT.md` |
| **8.7** Final verification | What was run, what could not be, and the iOS gap | `docs/PHASE_8_VERIFICATION.md` |

---

## 2. The Directorate's report, in one command

```
GET /kpis/report?quarter=2026-Q1        (Admin only)
```

Returns the figures the proposal promised the Board in §7, with the one target the
brief states judged rather than left to the reader:

| Figure | In the response | Target judged? |
|---|---|---|
| Tracts shared / opened | `tractsShared`, `tractsOpened` | — |
| Decisions recorded | `decisions` | — |
| % contacted within 24 hours | `contactedWithin24hPct` | — |
| Follow-up completion | `followupCompletionPct` | **`target: 60`, `met: true/false`** |
| % baptised within 6 months | `baptisedWithin6MonthsPct` | — |
| % planted within 6 months | `plantedWithin6MonthsPct` | — |
| Neglected converts | `neglectedConverts` | — |
| Active soul-winners | `activeSoulWinners` | — |
| Parishes onboarded | `parishesOnboarded` / `parishesTotal` | — |
| Converts and members, per country and region | `countries[].regions[]` | — |

**The SQL is verified against a database, not against itself.** `apps/api/test/kpi-probe/`
seeds a fixture whose every figure is derived by hand in `seed.sql`, runs the statements
straight out of `kpis.service.ts`, and asserts the known answers. On the Q1 2026
fixture: 3 tracts shared, 3 opened, 13 decisions, **38%** contacted within 24h, **75%**
follow-up completion, 15 baptised, 8 planted, 0 neglected, 1 active soul-winner, 2/2
parishes, 16 converts, 18 members; Nigeria 10 converts / 3 members, Ghana 3.

Periods are refused rather than guessed: a missing parameter or a window that runs
backwards is a `400`, because a report that silently defaults to "this quarter" looks
right while being about the wrong months.

**What is not delivered: PDF.** CSV and SpreadsheetML 2003 `.xls` only (A-29).

---

## 3. The operating picture

```
GET /operations?windowHours=24          (Admin only)
```

One report, three sections, each graded `ok` / `warn` / `critical`, with the overall
status the **worst** of them:

| Section | `warn` | `critical` |
|---|---|---|
| Database | latency ≥ 200 ms | ≥ 1000 ms, or unreachable, or schema not applied |
| Sync queue | conflicts ≥ 5% | ≥ 20% |
| Spend vs cap | ≥ 80% of a channel's monthly cap | 100%, or **any** message rejected |

`GET /metrics` is Prometheus text (version 0.0.4, `no-store`) with a per-route latency
histogram over the 11 default buckets. **Verified live in this sandbox**: a real
`prometheus_client` parser accepted every family, `/health`'s requests were counted, and
`/operations` returned 401 unauthenticated.

Two findings came from running it rather than reading it, and both changed the code:

1. **A 404 was counted by nothing.** Nest interceptors only see routed requests;
   Express answers an unknown path first. Measured: one 404 plus one scrape moved the
   total by 1, not 2. Fixed with a middleware for unrouted requests only, then measured
   again that routed requests are not double-counted.
2. **There is no Prometheus or Grafana here**, so `/metrics` is served by the API. The
   *format* is standard, so adding a scraper later is configuration, not a rewrite
   (D-59). No dashboard and no paging exists in this repository, and the doc says so.

---

## 4. A user can tell us what is wrong

Three screens, all reachable from "More":

| Screen | Who | What it does |
|---|---|---|
| `/feedback` | every role | Send a message under a category, and see the office's reply on your own message |
| `/feature-requests` | every role | Read the idea log, vote once, see when a shipped idea arrives and in which release |
| `/admin/feedback` | Admin | The inbox: counts that filter, unhandled first, a reply box that marks a message answered |

The access rule is in the **database** (`021_feedback.sql`), not only the controller: a
user reads their own messages; Admin reads the inbox. Two things that look like details
and are not:

- **"One vote per person" is a table, not an index** (D-63). The obvious unique index on
  `feature_request (user_id, id)` can never fire, because `id` is the primary key. Votes
  live in `feature_request_vote`, and the count is recomputed from it rather than
  incremented, so a double tap cannot drift it.
- **A shipped idea must name its release** (D-64). "Shipped" with no version cannot
  answer the only question a user has: when does this reach me.

The migration was executed against a real PostgreSQL 16 and four failures were induced
on purpose — over-length body, empty body, unknown category, duplicate vote — and every
one was rejected as intended.

---

## 5. The documents that let someone else take over

This is the part that is easy to under-value and hardest to buy back later.

| Document | Answers |
|---|---|
| `SYSTEM_BIBLE.md` | What the system is, all 25 tables, every module, where each credential lives, how to build for Android/iPhone/Windows |
| `MAINTENANCE.md` | What to do monthly, how to restore, how to rotate a key, how to add a country, how a data-removal request is handled, what to ask an auditor |
| `RELEASES.md` | Monthly cadence, the hotfix path, what "green" means, the changelog rules |
| `DECISIONS.md` | 70 entries, each with the alternative it rejected and why |
| `FINAL_REPORT.md` | Every proposal feature mapped to where it was delivered |

**Writing them found real defects**, which is the argument for writing them:

- `COMPLIANCE.md` §7.3 said rotating `JWT_SECRET` ends all sessions. It does not: that
  signs the 15-minute access token. `TOKEN_PEPPER` is what ends a session, because
  refresh tokens are matched by a `sha256()` HMAC keyed by it (D-66). In an incident,
  rotating only `JWT_SECRET` buys about fifteen minutes.
- The app reported **version 0.5.0** until this phase's close, so for the whole of
  Phases 7–8 every artefact misreported itself, including the version in a feedback
  message. It now reads `0.8.0+8` and four sources are guarded in CI by
  `tools/check_version.py` (A-31). There is still **no `v0.5` tag** and no release
  has shipped (D-65).

---

## 6. Demonstration script

For a room. Ten minutes.

1. **Sign in as Admin** (`admin@goye.test` in the demo tenant).
2. **`/admin/kpi`** — the current quarter. Point at the 60% follow-up target tile: it is
   green or red, not a number the reader has to judge. Switch quarter → year, narrow to
   one country, export. *The exported file is named from the report's own label*, so a
   Q1 export opened in December is `…2026-Q1.csv`.
3. **`/operations`** — one status for the whole system. Note what it is honest about: no
   dashboard, no pager.
4. **`/feedback`** — send a message as a leader. Send it as *a question*, not a bug, so
   the category reaching the server is visible in the inbox.
5. **`/admin/feedback`** — the message appears at the top, counts above it. Reply, mark
   answered.
6. **Back to `/feedback` as the leader** — the office's reply is on their own screen.
   This is the loop the phase exists to close.
7. **`/feature-requests`** — vote on an idea, watch the count recompute from the server,
   and show a shipped idea naming its release.

---

## 7. Test evidence

| Suite | Result |
|---|---|
| API | **255 passing, 17 suites** |
| KPI SQL against real PostgreSQL | green in CI (`kpi-probe`) |
| Feedback constraints against PostgreSQL 16 | four induced failures, all rejected |
| Flutter | 21 feedback widget tests + the existing 25 files; `flutter analyze` clean |
| Translations | 487 keys × 6 languages |
| OpenAPI / Dart client | 72 paths, 84 operations, 98 schemas; all three checkers OK |

CI on `a1f0acf`: API, OpenAPI + Dart client, Flutter, Docker, Infra, Windows and Android
**green**. `iOS` and `Deploy` did not run on a branch push and are not claimed.

---

## 8. What this phase does not claim

Stated here as it is in every other document, because it is the truth of the project at
this point:

- **Nothing is deployed.** Ten credentials in `CREDENTIALS_NEEDED.md` are unsupplied.
- **iOS has never run on a device** and has produced no signed artefact.
- **The load test's figure is 2 s p95 at 100 users on a 2-core sandbox**, not the
  proposal's 10,000 (A-25).
- **Cost per soul followed is partial**: spend and convert counts both exist and are
  never divided.
- **There is no PDF export**, no Grafana, and no background scheduler.

The roadmap in `FINAL_REPORT.md` §6.2 puts the credentials and the pilot first, because
nothing else on it can be evaluated until there is a running system.

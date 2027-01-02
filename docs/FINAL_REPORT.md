# Go-Ye — Final Report

**What was built, where it is, what is proven, and what is not.** Phase 8.6.

Sources this maps: `docs/proposal.pdf` / `proposal.docx` (the proposal to the
Directorate) and `docs/soulwinning.png` (the implementation flowchart). Every claim
below cites a file, an endpoint, a test or a recorded run. Where a feature is partial,
it is marked **partial** and the missing part is named — a report that quietly rounds a
gap up is the one thing this document must not be.

---

## 1. The one-paragraph summary

The proposal asked for one product on three platforms behind one backend: share a
tract, record a decision in under a minute with consent, never lose a convert to
follow-up gaps, and roll the numbers up the church's seven-level hierarchy to the
Directorate. **That is delivered and tested**, as an API of 72 paths / 84 operations
(`apps/api/openapi.json`), a Flutter client built for Android and Windows, a
PostgreSQL schema of 25 tables with row-level security, and a monitoring and KPI layer.
It has **not been deployed to production** and **has not been run on an iPhone**, and
those two sentences are the honest headline.

---

## 2. Module by module, against the flowchart

The flowchart names three core modules. Here is each, with what exists and how it is
proven.

### Module A — Digital Tract Sharing

| The flowchart says | Status | Where |
|---|---|---|
| Tract library: video, slides, multi-language text | **Delivered** | `tracts` table; `tracts.kind` enum is `text` \| `slides` \| `video`, with `language` and `media_url` on every row. `apps/api/src/tracts/` |
| Content management for admins | **Delivered** | `POST /tracts`, `POST /tracts/:id/publish` — Admin only |
| Share via WhatsApp / SMS / public link | **Delivered** | `POST /tracts/:id/share` returns a public token; `GET /t/:token` serves it with no session; the client hands it to `share_plus` (see the `clipboardWriterProvider`/share path in `apps/mobile_desktop/lib/features/tracts/`) |
| Trackable share links & analytics | **Delivered** | `tract_shares` + `tract_views`; `GET /tracts/analytics` reports shared **and opened** per tract. This is the "opened" figure in the KPI report |

One thing the flowchart does not draw and the proposal implies: **sharing to a specific
phone number** through the messaging provider exists in the API (`tract_share` is a
message kind in `message-channel.ts`), but the client's primary path is the OS share
sheet. Both work; the share sheet is what a user will actually touch.

### Module B — Convert Journey Tracker

| The flowchart says | Status | Where |
|---|---|---|
| Register new convert (name, phone, location, decision date) | **Delivered** | `POST /converts` (`CreateConvertDto`), and `POST /converts/batch` for several at once |
| Assign to soul-winner & parish | **Delivered, but differently from the proposal's wording** | The soul-winner defaults to the caller — the worker who won the soul keeps it. The parish is **suggested**, not auto-assigned: the form offers the parish in the caller's visible subtree nearest their own level, and the user can change it. Coordinates are not collected (no location plugin in this dependency set), so "nearest the convert's home" is replaced by "nearest in the caller's subtree" — a deliberate, documented decision (D-22), not an omission. The proposal's wording implies GPS assignment; that is the roadmap item in §6.2 #3 |
| Stage pipeline: New Convert → Believers' Class → Baptismal Class → Baptised → Planted in Parish | **Delivered** | `convert_stage` enum; `stage_history` records each move; only *Planted in Parish* may be promoted, once (A-15) |
| Progress dashboard & reports | **Delivered** | `GET /dashboards/me`, `/dashboards/unit/:id`, `/dashboards/children`, `/dashboards/export`; and the Phase 8.1 `GET /kpis/report` for the Directorate |

### Module C — Follow-up Reminders

| The flowchart says | Status | Where |
|---|---|---|
| Scheduler for prompts (Call, Pray, Visit) | **Delivered as a task ladder, not a running scheduler** | `TASK_LADDER` in `followup.service.ts` creates a Day 1 / 3 / 7 (+ week 2) task per convert **inside the same transaction as the convert**, so a convert can never exist without its ladder (`converts.service.ts:368`). There is **no background job runner**: tasks fall due, and the worker's screen shows what is due today |
| Push notifications, SMS, email | **Built, providers unconfigured** | Four channels behind one interface (`integrations/channels/`): FCM push, Termii/Twilio SMS, WhatsApp, SMTP email, all selectable by env. With no provider supplied, SMS and WhatsApp are **mocked — the code is printed to the API log** (`CREDENTIALS_NEEDED.md` #3), which means a real phone cannot receive an OTP. Push defaults to mock |
| Log follow-up outcomes | **Delivered** | `POST /followup/tasks/:id/complete`, `followup_logs` |
| Escalate missed follow-ups | **Delivered** | `POST /followup/escalate` moves an overdue task one step up (worker → pastor → area leader), idempotent, with a simulable clock for testing |
| Flag neglected converts | **Delivered** | `neglectedConverts` in the dashboard roll-ups and the KPI report (`019_neglected_rollup.sql`) |

---

## 3. The rest of the flowchart, phase by phase

| Flowchart box | Status | Evidence |
|---|---|---|
| **Phase 1** — stakeholder engagement, user roles defined | **Delivered as documents** | `docs/REQUIREMENTS.md`; nine roles in the `user_role` enum |
| **Phase 2** — Flutter app, Node API, PostgreSQL, cloud hosting | **Delivered except hosting** | Flutter + NestJS 10 + PostgreSQL; `infra/terraform/` written and `terraform validate` passes in CI, but **`terraform apply` has never run against a real AWS account** — the credentials are not supplied |
| **Phase 3** — core modules | **Delivered** | §2 above |
| **Phase 4** — OTP/role-based auth, NDPR/GDPR privacy, offline-first sync, multi-language | **Delivered** | OTP + email/password (`auth`); RLS, consent, retention, erase (`privacy`, `015`); `sync_events`/`sync_conflicts` (`014`); six languages (487 keys × 6, `tools/check_i18n.py`) |
| **Phase 5** — unit/integration tests, usability testing, pilot in parishes | **Tests delivered; pilot not run** | 255 API tests in 17 suites, 27 Flutter test files, a hierarchy suite, a load test (2 s p95 at 100 concurrent users on a 2-core sandbox — A-25 states what that does and does not prove). **No pilot has been run with real users**; `docs/PILOT_PLAN.md` is ready and the feedback template exists, but running it needs the deployment that needs the credentials |
| **Phase 6** — publish to Play/App Store, web dashboard live, nationwide rollout | **Builds delivered; publishing not** | Android AAB + signed APK build in CI; Windows installer path with hash verification; **nothing published to Play or the App Store**; iOS never produced a signed artefact; no rollout |
| **Phase 7** — train workers, user guides, video tutorials, helpdesk | **Guides delivered; videos not** | Nine PDF training guides (`docs/training/`, generated by `tools/gen_training_guides.py`); in-app tour and help screens; **no video tutorials were produced**, and the helpdesk is a documented process, not a running service |
| **Phase 8** — KPIs, feedback loop, new features & content updates | **Delivered** | KPI report (8.1), operational monitoring (8.2), feedback + feature-request log + release process (8.3), maintenance runbook (8.4), this system bible (8.5) and this report |

---

## 4. The proposal's own success metrics — can each be produced?

The proposal commits to reporting these to the Board. For each: **can the system
produce it today, and from where.**

| Metric (proposal §7) | Produced? | Source |
|---|---|---|
| Tracts shared **and opened** | **Yes** | `GET /kpis/report` → `tractsShared`, `tractsOpened`; `GET /tracts/analytics` |
| Decisions for Christ recorded | **Yes** | `decisions` in the KPI report |
| % contacted within 24 hours | **Yes, to the day not the hour** | `contactedWithin24hPct`. A decision is stored as a date, so the window is the decision day plus the next (A-27, D-31). The stricter hour-level rule is documented and was measured against it (15% vs 38% on the fixture) |
| Follow-up completion rate (target ≥ 60%) | **Yes, with the target judged** | `followupCompletionPct` against `followupCompletionPct.target = 60`, `met` flagged in the response (D-33) |
| % baptised / % planted within 6 months | **Yes** | `baptisedWithin6MonthsPct`, `plantedWithin6MonthsPct`. Not bounded by the reporting period — a six-month rate inside a quarter would be misleading (D-32) |
| Neglected converts count | **Yes** | `neglectedConverts`, rolled up from `019` |
| Active soul-winners, parishes onboarded | **Yes** | `activeSoulWinners`, `parishesOnboarded`/`parishesTotal`. "Onboarded" means the parish **registered a convert itself** (A-28) |
| Cost per soul followed | **Partial** | Spend per channel per month is exact (`message_usage`, `GET /notifications/usage`, and the cap grading in `/operations`). Dividing it by converts followed is arithmetic the report does **not** do — the two figures are both available but not combined |
| Total converts, total members, per country and per region | **Yes** | `countries[].regions[]` in the KPI report |

That is **eight of nine met, one partial.** The partial is a missing division, not
missing data, and is a roadmap item in §6.

The report is exportable as **CSV and SpreadsheetML 2003 `.xls`**, not PDF (A-29 — no
PDF library can be fetched in the build environment).

---

## 5. Test evidence

Everything here is a recorded run, not a description.

| Suite | Result | Where |
|---|---|---|
| API unit/integration | **255 passing, 17 suites** | `apps/api/src/**/*.spec.ts`, run by `jest` |
| KPI SQL against real PostgreSQL | **Passing in CI** | `apps/api/test/kpi-probe/` — a schema, a seed with known answers, and a `run.py` that asserts the SQL returns them (D-34) |
| Feedback migration constraints | **Executed against PostgreSQL 16, failures induced on purpose** | `021_feedback.sql`: over-length and empty body, unknown category, and a duplicate vote each rejected; the touch trigger fired |
| Flutter | **21 feedback widget tests + the existing 25 test files**; `flutter analyze` clean | `apps/mobile_desktop/test/` |
| Hierarchy / RLS | **Passing** | the hierarchy suite; `GET /stats/unit/:id/verify` compares cache to live |
| Load | **2 s p95 at 100 concurrent users, 2-core sandbox** | `apps/api/src/db/scripts/load-test.ts`; A-25 states the extrapolation |
| Generated client consistency | **OK** — 98 models, 84 operations | `tools/check_dart_client.py`, `check_dart_symbols.py` |
| Translations | **OK — 487 keys × 6 languages** | `tools/check_i18n.py` |

**CI, as reported on the commits in Phase 8:** API, OpenAPI + Dart client, Flutter,
Docker, Infra, Windows and Android all green. `android-emulator` flaked once on a
Gradle configuration step and passed on re-run; `iOS` and `Deploy` did not run on
branch pushes and are not claimed.

**The figure the KPI SQL is verified against** (`kpi-probe`, Q1 2026): 3 tracts shared,
3 opened, 13 decisions, 38% contacted within 24h, 75% follow-up completion, 15
baptised, 8 planted, 0 neglected, 1 active soul-winner, 2/2 parishes, 16 converts, 18
members; Nigeria 10/3, Ghana 3.

---

## 6. Known limitations, and the recommended roadmap

### 6.1 Limitations that affect a claim to the Board

| Limitation | Consequence | Reference |
|---|---|---|
| **Not deployed.** Ten credentials unsupplied | No production system exists; the pilot has not run | `CREDENTIALS_NEEDED.md` |
| **iOS untested on a device**, no signed artefact | "iPhone" is a supported build target, not a supported product | `SYSTEM_BIBLE.md` §11 |
| **SMS mocked** without a provider | Real-phone login does not work outside Admin email | `CREDENTIALS_NEEDED.md` #3 |
| The app **reported version 0.5.0** until the Phase 8 close | Corrected to `0.8.0+8` and guarded in CI; still **no release has shipped**, so `0.8.0` names a build nobody has installed | A-31, `RELEASES.md` |
| No **production load test** | 2 s p95 is a sandbox measurement at 100 users, not 10,000 | A-25 |
| Device store **not encrypted** | A shared phone is only as safe as the OS sandbox | A-20 |

### 6.2 Recommended roadmap, in the order that removes the most risk per week

1. **Supply the credentials and deploy staging.** Nothing else on this list can be
   evaluated until there is a running system: the pilot, the load test against real
   hardware, the SMS path and the release catalogue all depend on it. This is one
   week of owner time and it gates everything.
2. **Run the five-parish pilot** (`PILOT_PLAN.md`). The proposal's own gate. Publish
   the results with `PILOT_REPORT_TEMPLATE.md`, including what the users hated.
3. **GPS-based parish suggestion** (D-22's planned successor). The current rule —
   nearest parish *in the caller's subtree* — is honest and in scope, but it is not
   what the proposal describes. Real "nearest to the convert's home" needs coordinates,
   which is a new plugin, a privacy decision (storing a person's location), and a
   geocoding dependency. Decide that on its merits rather than assuming it.
4. **A background reminder job.** Today a task falls due and waits for someone to
   open the screen. A daily job that sends the Day-1 push is what the proposal
   describes, and it needs a scheduler, an idempotency key and a failure alert — which
   is exactly the "tested job and an alert" that `COMPLIANCE.md` §7.1 already refuses to
   automate retention without.
5. **Cost per soul followed.** Two figures exist; join them in `KpiTotalsModel`.
   Cheapest item here, and it is a metric the Board was promised.
6. ~~Fix the version line and add the CI check~~ — **done at the Phase 8 close**: `tools/check_version.py`, with mutation tests, in two workflows. What remains is a first actual release.
7. **iOS on a real device**, once an Apple account exists, and then the TestFlight
   entry in `/releases/latest` becomes true rather than aspirational.
8. **The annual independent audit** (`MAINTENANCE.md` §9), before real names are
   stored at scale — the proposal promises exactly this before Phase 2.

### 6.3 Known defects to fix, not features to add

- ~~`COMPLIANCE.md` §7.3 misdescribes `JWT_SECRET` rotation~~ — **corrected** (D-66,
  D-69); the sign-off table below it is still blank, which is the open part.
- No `v0.5` tag exists; the tag list jumps `v0.4` → `v0.6` (D-65). Deliberate: a tag
  back-filled months later claims a release that did not happen.
- ~~8 OpenAPI operations still return `dynamic`~~ — **7 of the 8 were never a defect,
  and the eighth is now typed** (D-70). Six return no body at all (204, or
  `Promise<void>`), and `/metrics` returns `text/plain`, which is not a JSON model to
  type. Only `POST /privacy/{entity}/{id}/consent` had a real object behind a
  `dynamic`: it returns `{ok, action, textVersion}` and its `@ApiCreatedResponse` lacked
  `type:`, so the generated Dart returned `ApiResponse<dynamic>` for a known shape. It
  now returns `ConsentResultModel`.

---

## 7. What this project actually demonstrates

Beyond the features: the proposal promised the church would **own everything** and that
builders leaving must not end the project. The delivery that matters for that promise
is not the app — it is `docs/SYSTEM_BIBLE.md`, `MAINTENANCE.md`, `RELEASES.md`,
`DECISIONS.md` (70 entries, each with the alternative it rejected) and
`ASSUMPTIONS.md`. Someone who has never met this codebase can deploy it, rotate its
keys, restore its database, onboard a parish and cut a release from those documents
alone. That was the actual test, and it is the one thing here that is genuinely hard to
buy back later.

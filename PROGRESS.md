# Go-Ye — Progress

Product: Go-Ye, RCCG Soul-Winning & Follow-Up Portal (Vision 2032 / LightUp Campaign). Builder: Infoflex.
Memory rule: at the start of every phase and after any interruption, re-read `docs/MASTER_SPEC.md` and this file before doing anything.

## Current phase

Phase 3 — Core Module Development: **complete, exit gate met** (all 3.0–3.6 items
green; backend, Flutter analyze/widget tests, Android debug build, Android
emulator sign-in gate and the Windows release + sign-in gate all pass in CI).
**Phase 4 — Integration & Security is complete** (tag `v0.3`): 4.1–4.6 delivered,
all seven CI workflows green, walkthrough in
[`docs/phase-4-demo.md`](docs/phase-4-demo.md). Code signing stays deferred to
Phase 6 (D-35).

**Phase 5 — Testing & Pilot is complete** (tag `v0.4`, superseded by the fixes
below): 5.1–5.7 delivered, walkthrough in
[`docs/phase-5-demo.md`](docs/phase-5-demo.md), and the pilot documents a field
team can run (`docs/PILOT_PLAN.md`, `docs/PILOT_FEEDBACK_TEMPLATE.md`,
`docs/PILOT_REPORT_TEMPLATE.md`, `docs/INSTALL_ANDROID.md`).

**Phase 5 post-tag hardening.** The tag was cut before the client suites had ever
run anywhere. Making them run — and making CI say *why* when they did not — took
longer than the phase itself and found four defects in the Phase 5 code, all of
which the pilot would have hit in the field:

| Defect | Consequence |
|---|---|
| `sync_providers.dart` classified every 4xx except 408/429 as permanent | a **401 deleted the user's queued record** — an expired session destroyed field work |
| `SyncQueue.flush()` skipped a write inside its backoff window | newer writes **overtook** older ones, reordering the user's records on the server |
| `DrilldownTable`'s `_cell()` had two hard-coded 74 px children | a constant **159 px overflow** at 320 dp — the low-end phone this phase exists for |
| `offline_sync_test.dart`'s `baseUrl` read `HttpServer.port` lazily | reading it after `close()` threw, so "offline" tests crashed instead of exercising the queue |

Three more were self-inflicted during this work and are recorded in
`docs/DECISIONS.md` (D-45): a Gradle `productFlavors` block that made every
`flutter build apk` require `--flavor`; `java.util.Properties()` written fully
qualified in `.gradle.kts`, which Kotlin cannot resolve; and an
`android-emulator-runner` input (`sdcard-size`) that does not exist, so the
low-end job failed before booting a device and blamed its own fixture for an OOM.

What Phase 5 could not prove is written down rather than glossed: the app and
Windows builds, the Dart suites and the Android release are **CI-only** (no Dart
SDK, Windows toolchain or emulator in this sandbox), iOS is **documented, not
built** (no macOS runner), and the 60-second form, the 24-hour contact rate, data
loss and leaders' totals are **field questions** the pilot exists to answer.

### Phase 6 — Deployment & Rollout, in progress

| Task | State |
|---|---|
| 6.1 Production IaC, tested restore, alerts | ✅ committed — Terraform stack (RDS Multi-AZ + 30-day PITR, ElastiCache, ECS + autoscaling, S3/CloudFront, ACM/Route 53, two envs, SSM secrets, health checks, CloudWatch + SNS alarms), `infra/scripts/test-restore.sh` (5 stages, exit 77 without client tools), `deploy.yml` (OIDC, ECR **digest** pin, migrate before rollout, `/health` asserting `"schema":true`), `infra.yml` (weekly restore drill into a separate `goye_restore_test`) |
| 6.2 First Admin, forced password change, org import | ✅ committed — `bootstrap-admin` CLI (no password in argv or env history), signed `pwd` JWT claim enforced in one guard (D-48), `ChangePasswordScreen` + router status `mustChangePassword`, CSV org import with 11 tests |
| 6.3 Android release + store pack | 🟨 this commit — listing copy, Data Safety, content rating, feature-graphic brief, screenshot shot list, reviewer notes (`docs/store/android/`), Play icon flattened onto navy, `minSdk = 24` pinned, **and a release-blocking bug fixed: `INTERNET` was declared only in the debug/profile manifests, so a Play build had no network** (D-50), now gated by `verify_android_release.py`. **Not done here:** no keystore, so no signed `.aab`; no screenshots captured; no store submission |
| 6.4 iOS release + store pack | 🟨 this commit — listing copy, keywords, App Privacy labels, review notes, signing/TestFlight plan (`docs/store/ios/`), 1024 icon, `ITSAppUsesNonExemptEncryption` set. **Not done here:** no macOS runner, no Apple account — **no iOS build has ever been made**, and `ios.yml` remains an `if: false` stub that says so |
| 6.5 Windows release + update endpoint | 🟨 this commit — `GET /releases/latest` (public, throttled, numeric version compare), the app's updater (hand-written SHA-256, verified against `hashlib` on 5 inputs; https-only; refuses an unverified or short download), `UpdateBanner` in the shell (a *required* update is not dismissible), version stamped from `pubspec.yaml` 0.5.0+5. **Not done here:** no Windows toolchain, so nothing was installed, upgraded or uninstalled; the installer is unsigned until a certificate exists |
| 6.6 `docs/CREDENTIALS_NEEDED.md` | 🟨 this commit — every credential the repo actually reads, where it goes, what breaks without it, cost, and the order to buy them in; plus `docs/DEPLOY_RUNBOOK.md`. Two documentation defects found and fixed while checking it against the code: the release catalogue was never wired into the task definition, and the SSM path shape was invented (D-51) |
| 6.7 Production smoke test | 🟨 this commit — `tools/production_smoke.sh` (health + schema, the release catalogue, each client's `gate-status.txt`, dashboard stability across two reads, create-a-convert-and-read-it-back), `tools/read_gate_status.py` (android/windows/ios), wired into `deploy.yml` with `--read-only`. **Run here against a real `dist` build: 12/12 pass, exit 0**; without an attached client it exits 77, not 0. The real-device half (fresh install on Windows 10/11 and a 2 GB Android phone, an upgrade over the top, and the same convert appearing on both) is a manual step — §6 of `docs/phase-6-demo.md` |


## Phase status

| Phase | Name | Status |
|---|---|---|
| 0 | Foundations / setup (spec, branding, monorepo skeleton) | ✅ Complete |
| 1 | Requirements & Foundations | ✅ Complete (tag `v0.1`) |
| 2 | System Design & Backend | ✅ Complete (tag `v0.2`) |
| 3 | Core Modules (3.0 shell, 3.1 hierarchy mgmt, 3.2 converts, 3.3 members, 3.4 dashboards, 3.5 follow-up, 3.6 tracts) | ✅ Complete — backend, UI and the two client sign-in gates green in CI |
| 4 | Integration & Security | ✅ Complete, tagged `v0.3` — seven CI workflows green (signing → Phase 6) |
| 5 | Testing & Pilot (gate: pilot satisfactory? NO = back to Phase 3, YES = continue) | ✅ Complete, tagged `v0.4` — pilot execution is a field activity, not a build task |
| 6 | Deployment & Rollout | ✅ Complete, tagged `v0.6` — every task delivered; the parts that need an account or a device are marked "ready to submit" in `docs/CREDENTIALS_NEEDED.md` |
| 7 | Training & Adoption | ✅ Complete (tag `v0.7`) — guides ship with placeholders for 8 screenshots; the 5 videos are not recorded |
| 8 | Monitoring & Continuous Improvement | ✅ Complete (tag `v0.8`) — **8.7 records three items it could not verify**: hierarchy suite and load test not runnable in the build sandbox, iOS never verified, cross-client proof is an auth gate not a visual diff |

## Phase 1 — tasks

| Task | Deliverable | Status |
|---|---|---|
| 1.1 | `docs/REQUIREMENTS.md` — user stories per role (Admin, 6 unit leaders, soul-winner, follow-up worker, convert; convert registration at every level, member register, dashboards, Admin country drill-down) | ✅ |
| 1.2 | `docs/PERMISSION_MATRIX.md` — role × action table with exact `path <@` subtree rules | ✅ |
| 1.3 | `docs/ARCHITECTURE.md` — Mermaid ERD, hierarchy diagram, system architecture diagram | ✅ |
| 1.4 | `assets/branding/generated/` — transparent PNG master + Android/iOS/Windows icon sets | ✅ |
| 1.5 | Monorepo: Flutter app (`apps/mobile_desktop`, android+ios+windows), NestJS API (`apps/api`), shared package (`packages/shared`), lint/format, `.env.example`, `Dockerfile`, `docker-compose.yml` | ✅ |
| 1.6 | CI: `.github/workflows/{api,flutter,android,android-emulator,windows,ios,docker}.yml` | ✅ |
| 1.7 | Hello-world: API `GET /health`; Flutter splash with logo + "Built by Infoflex" footer running on Android emulator and as a Windows `.exe` | ✅ |

## Phase 1 — Exit Gate record

| Gate | Evidence | Result |
|---|---|---|
| All `/docs` exist and match the Master Spec | `REQUIREMENTS.md`, `PERMISSION_MATRIX.md`, `ARCHITECTURE.md`, `ASSUMPTIONS.md`, `DECISIONS.md`, `phase-1-demo.md` | ✅ |
| CI green — API tests | workflow `API — lint, test, build` — run 47825064353 (lint, unit, e2e, build, `/health` smoke) | ✅ |
| CI green — Flutter tests | workflow `Flutter — analyze and test` — run 47825064332 (`--fatal-infos` + `flutter test`) | ✅ |
| CI green — Android build | workflow `Android — debug build` — run 47825922471 (APK built + uploaded) | ✅ |
| CI green — Windows build | workflow `Windows — release build` — run 47829683363: release exe built, launched, window title asserted, screenshot captured | ✅ |
| Windows `.exe` launches showing logo | `windows.yml` launch smoke step: starts `goye.exe`, asserts window title contains `Go-Ye`, captures screenshot | ✅ |
| `docker-compose up` → Postgres + Redis + API, working `/health` | workflow `Docker — compose smoke test` — run 47825064261 | ✅ |
| Android emulator run | workflow `Android — emulator smoke run` — run 47848583324: APK installed, `com.infoflex.goye` focused, screenshot >20 KB | ✅ |
| `docs/phase-1-demo.md` + PROGRESS updated + tag `v0.1` | this file, `docs/phase-1-demo.md`, git tag `v0.1` | ✅ |

Full narrative with run URLs: `docs/phase-1-demo.md`.

## Phase 2 — tasks

| Task | Deliverable | Status |
|---|---|---|
| 2.1 | DB schema: `ltree` + migrations `001_init` … `006_rls_hardening` for `org_units`, `users`, `converts`, `members`, `followup_tasks`, `followup_logs`, `stage_history`, `tracts`, `tract_shares`, `audit_logs`, `sync_events`, `unit_stats` + every Master Spec index | ✅ |
| 2.1b | Hierarchy trigger + constraint: parent level must equal child level − 1; ltree path derived from the parent; a move rewrites every descendant path in the same transaction | ✅ |
| 2.2 | RLS on `converts`, `members`, `followup_tasks`, `followup_logs`, `tract_shares`, `unit_stats`: read where `path <@ caller.path` (Admin all), insert only into the own subtree, update/delete own-unit rows only; per-request identity via `set_config('app.user_id', …, true)` | ✅ |
| 2.3 | Auth: phone OTP (mock SMS in dev, codes hashed, single-use, rate limited), email+password for Admin (bcrypt), JWT access + rotating refresh tokens, `RolesGuard` + `UnitScopeGuard` | ✅ |
| 2.4 | Endpoints with OpenAPI + validation: org-units CRUD (+ `/children`, `/stats`, `/move`), users CRUD (+ `/me`), converts CRUD (+ `/history`, `/promote`), members CRUD, `/stats/me`, `/stats/unit/:id`, `/stats/unit/:id/verify`, `/admin/countries`, `/admin/countries/:id/regions`, `/admin/summary` — every figure returned as direct **and** total | ✅ |
| 2.5 | Seed: Admin; 2 countries × 2 regions × 2 provinces × 2 zones × 2 areas × 2 parishes; every unit owns ≥ 2 converts and ≥ 2 members; one user per level; `--bulk=10000` option | ✅ |
| 2.6 | Dart client generated from OpenAPI into `packages/shared` (37 models, 34 operations, zero third-party deps) | ✅ |
| 2.7 | Hierarchy test suite against real Postgres (no mocks), cases 1–11, plus a route-completeness suite covering the remaining CRUD surface | ✅ |

## Phase 2 — Exit Gate record

| Gate | Evidence | Result |
|---|---|---|
| Migrations run on an empty DB | dropped + recreated `goye_empty`, `npm run db:migrate` applied all 6 migrations in one pass; re-proven in CI on a fresh Postgres service (`Migrate` step, both Postgres jobs) | ✅ |
| Seed completes | 126 units / 255 users / 252 converts / 252 members / 126 `unit_stats` rows, 0 units below the ≥2 rule, 0 cache drift; `--bulk=10000` → 10,252 each in ~1.5 s | ✅ |
| Hierarchy suite 100% | `npm run test:hierarchy` — **34/34** (16 hierarchy cases incl. 1–11, 18 route-completeness cases) against real Postgres as the non-superuser `goye_app` role; re-run in CI on a fresh Postgres service — workflow `API — lint, test, build` run 47871068910 (job `Hierarchy + routes on real Postgres`) | ✅ |
| OpenAPI generated | `npm run openapi` — 26 paths, 37 schemas, written from the booted Nest app | ✅ |
| Dart client compiles | `dart pub get` + `dart analyze --fatal-infos --fatal-warnings` on the regenerated client in `.github/workflows/openapi-client.yml` — workflow `OpenAPI + Dart client` run 47871068851 green (spec generated from the compiled app, no drift, generator clean, analyzer clean); structure also verified locally by `tools/check_dart_client.py` | ✅ (CI) |
| Unit-test coverage ≥ 80% of business rules | `npm run test:cov` — **Statements 85.67%, Branches 76.66%, Functions 88.16%, Lines 86.92%** (gate: statements/lines/functions ≥ 80%) | ✅ |
| `docs/phase-2-demo.md` (curl per level + Admin drill-down) | `docs/phase-2-demo.md` | ✅ |
| PROGRESS updated + tag `v0.2` | this file + git tag `v0.2` | ✅ |

### Phase 2 exit-gate CI evidence (all green)

| Workflow | Run | Covers |
|---|---|---|
| `API — lint, test, build` | 47871068910 | lint, 71 unit tests, build; fresh Postgres service, `goye_app` role, migrations, 34/34 hierarchy+routes, coverage gate |
| `OpenAPI + Dart client` | 47871068851 | spec generated from the compiled app, drift check, structural check, client regeneration drift check, `dart pub get` + `dart analyze` clean |
| `Docker — compose smoke test` | 47873276946 (`workflow_dispatch`, commit `db36767`) | `docker compose up` → Postgres + Redis + API healthy |

Two defects surfaced only in CI and are fixed at the source (not worked around):
`test/hierarchy/{setup-env,helpers}.ts` ignored a provided `DATABASE_URL` and fell
back to the sandbox default `localhost:5433`, so on a CI service the fixture and
the app under test read different databases; and the generator emitted
`if (x != null)` for non-nullable fields plus an unchecked `query!`, which
`dart analyze --fatal-infos` rejects.

## Slice 2 — reassignment, visibility, members, audit (server side)

Branch `arena/152eb11a-go-ye`. Flutter is out of scope for this slice.

| # | Item | Status | Evidence |
|---|---|---|---|
| 1 | Visibility after reassignment: owner keeps; receiving parish pastor sees and edits; worker sees and works (notes, stage, reminders); owner and ancestors see; a third parish cannot; counted once in roll-up | Done | `reassign.e2e-spec.ts` §1 (10 tests, incl. DB-level sibling check and roll-up); migration 025 (`converts_select`, `converts_update`, `converts_assignee_narrow`, `app_owner_unit_name`) |
| 2 | Side effects: close old worker's open reminders (done ones keep their person); fresh Day 1/3/7 plan; in-app notifications to worker and receiving pastor; audit row; push with in-app fallback | Done for in-app; **push partly met** | `reassign.e2e-spec.ts` §2 (simulated clock, exact due times). Push: `notifications-push.e2e-spec.ts` (7 tests, real DB) and `fcm-auth.spec.ts` (4 unit). The push goes through the existing `MessagingService` with the FCM channel and a service-account token. **No Firebase credentials yet**, so nothing is sent: the mock never counts as delivered. Owner action §5 in `docs/OWNER_ACTIONS.md`. |
| 3 | Members: leaders edit within their subtree (RLS, API, audit); outside is 403 | Done | `reassign.e2e-spec.ts` §3; `leader-edit.e2e-spec.ts`; migration 025 `members_update`, `member_audit` |
| 4 | Audit: Admin only; phones show last 3 digits; 24-month retention in `docs/COMPLIANCE.md` §10 | Done, with one open decision | `reassign.e2e-spec.ts` §4; `common/mask.ts`; `purge_audit_older_than`. **Open:** the older access log `audit_logs` keeps 7 years (migration 015). Not changed without a decision. |
| 5 | Prettier error at `phase4.e2e-spec.ts` line 750 | Done | `prettier --check "src/**/*.ts" "test/**/*.ts"` passes |

**Bugs found and fixed while testing.** The stage-history insert policy was owner-only, so any stage change by a leader or a worker was refused (42501). The owning-unit name lookup hid the owner from the receiving parish, so the decision returned 404 to the pastor it was sent to.

**Behaviour change.** The follow-up assignee may now change a decision's notes and stage (slice 2, item 1). The earlier follow-up spec asserted the opposite. That test was rewritten; renaming, reassigning and other fields are still refused.

**Not in this slice.** Flutter detail screen and offline sync for reassignment (slice 1, step 4). Push sending needs Firebase credentials (owner action §5), which are the only missing piece.

**Push, found on review.** The repo already had a messaging layer (`integrations/`, migration 013) with FCM, `device_tokens` and a monthly push cap. An earlier push build here duplicated it, and that was removed. The work is now: service-account token minting in `integrations/fcm-auth.ts`; `push_status` and `push_attempts` on `notifications` (migration 026); and the `POST /notifications/dispatch` Admin job.

**Known status of the branch.** Hierarchy and unit suites are green at the final run (see the run record). `Slice 2 complete` is **not** claimed as DONE until Slice 3 is complete.

## Done

- Phase 2 (2.1–2.7): append-only migration chain (`001_init` … `006_rls_hardening`), RLS policies for the record tables + `users`, hierarchy trigger that rewrites descendant ltree paths on move, unit_stats triggers + `refresh_all_unit_stats()`, OTP/password auth with rotating refresh tokens, the full CRUD + stats + admin API, the generated Dart client, and two suite files (hierarchy, routes) plus unit tests. 34 integration + 71 unit tests green; coverage 84.7%.
- Defects found and fixed while proving the above: `asSystem` ran a read-only transaction but token writes needed write access (split into `asSystemWrite`); a static array on the mock SMS provider leaked across module copies (now an injected singleton behind token `SMS_PROVIDER`); an untyped `$1` reused in `SELECT` + `WHERE` silently made the OTP `exists` check false; nested `asUser` calls opened a second connection and could not see uncommitted rows (now refused, and create/update are single CTEs); a column list reused across aliases via `.replace('u.', 'i.')` produced "missing FROM-clause entry" in users create; promoting a convert twice duplicated the member; `/admin/summary` shipped the raw `pg` QueryResult for `byStage`; `/auth/*`, org-unit and health responses were missing from the OpenAPI document.
- Phase 1 (1.1–1.7): all deliverables above committed on `arena/152eb11a-go-ye`; CI green for API, Flutter, Android, Android-emulator, Windows, Docker; iOS workflow intentionally stubbed (no macOS runner) and documented.
- Phase 0: read `proposal.pdf` (10 pages, full text + tables extracted), viewed `soulwinning.png` flowchart, viewed `logo.jpg` (APP logo) and `logo-source.png` (Infoflex logo); saved `docs/MASTER_SPEC.md`; copied uploads into `assets/branding/` and `docs/`; created monorepo skeleton; initial commit.

## Failing tests

None known — and that sentence has cost this project more time than any other.

`flutter.yml` was **never green between 5.1 and the end of the phase**. Every run
failed, and for six consecutive runs it failed *silently*: the step exit code said
1 and the annotations said nothing, because a bare failing command under `set -e`
aborted the per-file loop before it could annotate, and because the annotator was
fed six files' JSON reports concatenated — `flutter test` restarts test ids at 1 in
each process, so one file's failures overwrote another's names. The suite was
finally green on `d015ed1`. The four defects it then exposed are listed under
*Current phase* above.

Evidence as of `d015ed1`:

- `npm run test:cov -- --ci` — **304/304**, 17 suites, 90.4 / 76.82 / 90.9 / 91.65.
- `flutter analyze --fatal-infos` + `flutter test` — **green** (run 48086073673).
- API, OpenAPI + Dart client, Docker, Android debug, Android emulator sign-in —
  green on the same commit.
- `android-lowend` and `windows` — see *Known issues*; the Android input bug is
  fixed and re-running, the Windows build failure is still undiagnosed because the
  job-log endpoint is unreachable from this sandbox.
- iOS remains an intentional stub: it cannot run without a macOS runner.

## Known issues / carried forward

- **Logo resolution.** `logo.jpg` is 221×228 px, so icons above 192 px are upscaled and look soft. Re-run `tools/gen_flutter_platform.py`-adjacent icon pipeline when a higher-res original arrives (see `assets/branding/generated/README.md`).
- **gradle wrapper.** `android/gradle/wrapper/gradle-wrapper.jar` and `gradlew` are gitignored by the Flutter template: `flutter build` injects them on the runner. CI confirms this works; no action needed.
- **iOS not built.** Needs a macOS runner + Apple signing. `.github/workflows/ios.yml` is a documented stub with the activation steps.
- **Dart client compiled only in CI.** The sandbox cannot reach `pub.dev` or a Dart SDK download host, so `dart analyze` runs in `.github/workflows/openapi-client.yml`; locally the generated code is checked structurally by `tools/check_dart_client.py`. If CI and local ever disagree, CI is the authority. `apps/api/openapi.json` is committed (it is the published contract the client is generated from and CI drift-checks it).
- **Privileged DB role.** Migrations and the seed run as `DATABASE_ADMIN_URL` (owner) because `goye_app` is `NOSUPERUSER NOBYPASSRLS` and has no `CREATE` on `public`. The API itself always connects as `goye_app`, so RLS is genuinely in force.
- **Nest Swagger needs compiled metadata.** `npm run openapi` boots the built app; the tsx/ts-jest transpile path does not emit the decorator metadata DTOs need, so generating from source fails with "circular dependency detected". Always generate from `dist`.
- **Route surface.** Every table now has endpoints (`/followup/*`, `/tracts/*`,
  `/tracts/{id}/share`, `/t/{token}`) except `audit_logs`, `sync_events` and
  `unit_stats`, which are written by triggers/jobs and read through the
  dashboard aggregates.
- **Pilot artefacts need five repository secrets.** `android-release.yml` fails by
  design, before compiling anything, when `GOYE_SENTRY_DSN` (or the keystore group)
  is unset — I verified this by dispatching it: the annotation names the missing
  secret rather than producing a build that silently reports no crashes. To get the
  pilot packages, set `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` and `GOYE_SENTRY_DSN`, then dispatch
  the workflow. This is the one Phase 5 deliverable only the repository owner can
  finish, and it is a secret, not a code change.
- **Mock SMS only.** Codes are printed to the API log; Twilio/Termii land in Phase 4 behind the same `SmsProvider` interface.
- Sandbox cannot reach pub.dev / storage.googleapis.com, so Flutter runs only in CI; local Windows/Android runs were verified through GitHub Actions.

## Next step

Phase 3 is complete (evidence below). Await instruction to start **Phase 4 —
Integration & Security**. Re-read `docs/MASTER_SPEC.md`, this file, and
`docs/REQUIREMENTS.md` first, then plan 4.1–4.x against the Phase 3 exit gate.

## Phase 5 — tasks

| Task | Deliverable | Status |
|---|---|---|
| 5.1 | Full regression for every role: `roles.e2e-spec.ts` signs in all nine roles and checks both directions of the hierarchy; the drill-down/roll-up reconciliation test; `offline_sync_test.dart` drives the real `SyncQueue` over a real socket | ✅ `e549ee8`, `fc52863` |
| 5.2 | Load test: `seed-scale.ts` (1,000,000 converts / 500,000 members, seeded PRNG, 113s), `load-test.ts` (per-role virtual users, p50/p95/p99 per scenario against the 2s budget); dashboards and drill-downs moved onto the `unit_stats` roll-up | ✅ `c147d85`, `de9aac7` |
| 5.3 | Crash and stability: Sentry on all clients and the API; ≥99.5% crash-free sessions | ✅ `4375463` |
| 5.4 | Low-end usability: 2 GB Android profile, small iPhone, 1366x768 Windows | ✅ `a5ae8f3` |
| 5.5 | Pilot packages: `.aab`/APK, TestFlight, `GoYe-Setup.exe` + portable `GoYe.exe` | ✅ `9e7471f` (iOS documented only) |
| 5.6 | `docs/PILOT_PLAN.md` | ✅ |
| 5.7 | `docs/PILOT_FEEDBACK_TEMPLATE.md` + pilot report template with the decision gate | ✅ |

### Task 5.2 — what the load test found

The spec's target is 10,000 concurrent users with dashboards and Admin
drill-downs inside 2s at p95, on 1,000,000 converts and 500,000 members across
the hierarchy. Both numbers are measured here; three of the four findings were
defects no sequential test could reach.

| Finding | Evidence | Fix |
|---|---|---|
| **Every concurrent request 500'd** | `DbService.asUser` guarded nesting with one instance boolean, so request A's open transaction rejected request B on its own connection: 100% of dashboards failed at 20 users | per-call-chain `AsyncLocalStorage`; 4 unit tests including the overlap case (`c147d85`) |
| **`WRITE_OPENAPI=false` killed the server at boot** | the documented "do not write the spec" flag also aborted when Swagger could not build the document | a failed document costs `/docs` only; the spec is still served (a route test already asserted that) |
| **Dashboard took 4.4–8.2s** | six live `count(*)` passes over a 475,000-row subtree per load; `neglectedConverts` alone was 9.9s | every figure read from `unit_stats` (migrations 017/018/019), refreshed by triggers, rebuilt on read if over an hour old (`de9aac7`) |
| **`refresh_all_unit_stats` took 69s** | `NOT IN (SELECT id …)` materialised half a million ids | `NOT EXISTS` against the activity tables: 34s; one country 2.45s → 1.62s |

Result on the 1M fixture, after the fixes:

| Concurrency | Requests | Worst p95 | Worst p99 |
|---|---|---|---|
| 20 users | 2,586 | 543 ms | 1,047 ms |
| 100 users | 6,204 | 1,544 ms | 2,430 ms |

**Honest limitation.** This was measured against a local Postgres 17 on a 2-core
sandbox with the API in one Node process at 100 virtual users, not 10,000. The
budget is met with roughly 20x headroom on the slowest scenario, and the queries
are now index lookups rather than scans, so the per-user cost is flat — but the
10,000-user figure is an extrapolation, not a measurement, and the pilot must
re-run `load-test.ts` against the deployed instance before that claim is made.
Recorded as an assumption in `docs/ASSUMPTIONS.md`.

### Task 5.3 — crash reporting, and what "crash-free" can actually mean here

Both sides report to Sentry, but the app does not use `sentry_flutter`: pub.dev is
unreachable in the build sandbox, and an integration with a native layer could not
be compiled or reviewed here (D-18, D-43). Sentry publishes the wire format, so the
app posts the documented payload over its existing `dart:io` transport. That also
buys the property a field pilot needs most — a report is **queued on the device**
when the POST fails and sent on the next launch, so a crash in a village with no
signal is not lost.

Three constraints shaped both implementations:

| Constraint | Why | How it is enforced |
|---|---|---|
| Reporting must never break serving | a crashed crash-reporter is worse than none | every call wrapped; a throwing SDK, a malformed DSN or no DSN at all leaves the request path untouched (tested) |
| No personal data leaves the building | these rows are names, phone numbers and decision dates | `scrubEvent` / `buildCrashPayload` run on every event; `dataCollection` switches off users, headers, cookies and query strings; phone and email patterns are masked even inside a message |
| It is off unless configured | the test suite and a local run must need no network | no DSN means every call is a no-op |

Two defects found while building it:

- **The SDK fails silently.** `init('https://key@invalid.invalid/9')` succeeds,
  `captureException` returns an id, and `flush()` returns `true` with nothing sent.
  A typo'd DSN would have looked like working crash reporting. Both sides now
  validate the DSN's shape at boot and log the host they will send to.
- **`POST /converts/batch` swallowed its own bugs.** The endpoint returns 200 with
  per-row outcomes (right for a sync client), but a failure inside `insertOne` was
  indistinguishable from a validation error, so a real defect became
  `{ok: false, error: 'Could not store this record.'}` and reached nobody. The
  "caller's fault" SQLSTATEs are now enumerated and everything else is reported.

**The ≥99.5% crash-free figure is not a number this build can produce on its own.**
Sentry computes crash-free sessions from the SDK's session lifecycle, which the app
does not have without the SDK. The pilot therefore measures it from two sources —
uncaught Dart errors (reported, with the install id as denominator) and Android
vitals / TestFlight crash reports for native crashes — and `docs/PILOT_PLAN.md`
states the formula. Recording a green percentage with no traceable source would be
worse than two honest ones.

### Re-run after 5.3 (the exit-gate load check)

5.3 added work to the error path, so the load test was re-run against the built
`v0.4` API rather than trusting the 5.2 numbers:

| Run | Samples | Worst p95 | Worst p99 | Result |
|---|---|---|---|---|
| 100 VUs / 60 s, 1M converts, `goye_scale` | 6,346 | **1,191 ms** (`dashboard/area`) | 2,547 ms | **12/12 PASS** |

Every dashboard and drill-down stayed inside the 2 s budget with ~40% headroom on
the worst scenario, so adding crash reporting did not cost throughput.

The re-run also found a defect **in the load harness, not the app**: the script's
`DATABASE_URL` fallback documents connecting as `goye_app`, but row-level security
correctly hides `users` from that role, so a documented-usage run fails with "no
active users found — run `npm run db:seed`" on a fully seeded database. It now
reports how many `users` rows the connection can see and names RLS as the likely
cause. A diagnostic that sends the next person to re-seed a healthy database is
worse than no diagnostic.

### Task 5.4 — the three named devices

No emulator, no phone and no Windows machine exist in this sandbox, so this task
was split by what can actually be established here:

| Named device | What was verified | How |
|---|---|---|
| Windows laptop 1366x768 | layout, at every role and language | `test/lowend_layout_test.dart`, runs in the Flutter workflow |
| small iPhone (320x568) | layout, including 2x text | same suite |
| Android, 2 GB | layout at 360x640 | same suite; the *memory* half is CI-only |
| Android, 2 GB | overflow, Dart errors, OOM, process death, cold start | `android-lowend.yml` + `tools/android_lowend_check.sh` |

**1366x768 is the case that matters.** It is above the 900 px breakpoint, so the
app renders its wide layout in only 768 px of height — the one combination a
developer's 1440x900 window never tries. 1366x768 is still the most common laptop
panel sold.

**A Flutter overflow is not an exception.** It paints a yellow-black bar and calls
`FlutterError.reportError`. A widget test that only reads `tester.takeException()`
passes over a truncated screen, so the suite installs an error handler that chains
to the previous one and fails on `overflowed`. The fixture uses six-digit totals, a
long parish name and 100% rates for the same reason: `3` in a KPI tile proves
nothing about `999,999`.

**One real bug found and fixed:** `windows/runner/main.cpp` asked for 1280x720
*logical* pixels and `Win32Window::Create` multiplies that by the DPI scale. At 125%
— a setting cheap Windows laptops ship with — the window asked to be 1600x900 on a
1366x768 panel, and Windows placed the bottom-right corner (sign-out, minimise,
close) off-screen. It now fits the monitor's work area and centres itself.

**A decision recorded rather than made:** release minification stays off. It would
shrink the artifact for the target device, but R8 renames the symbols Phase 5.3
uploads and there is no `mapping.txt` upload job yet — turning it on alone would
trade a smaller download for unreadable crash reports. R8 and the mapping upload go
in together in Phase 6.

**Not verified here:** the Gradle `lowend` flavour has not been built, the C++
change has not been compiled, and neither Dart suite has been run — there is no
Dart SDK or Windows toolchain in this sandbox. All three are exercised by CI
(`flutter.yml`, `windows.yml`, `android-lowend.yml`). Treating them as green would
be the kind of claim this phase is meant to stop making.

## Phase 4 — tasks

| Task | Deliverable | Status |
|---|---|---|
| 4.1 | Integrations: one `MessagingService` funnel for SMS / WhatsApp / push / email; Termii, Twilio, Meta, FCM and SMTP adapters behind it; per-channel monthly caps counted in the database (reserved before the vendor call, released when the vendor refuses); mock fallback with one warning; `GET /notifications/usage` for Admin | ✅ `281ca3b` |
| 4.2 | Offline sync and conflict resolution: last-write-wins with a version column on converts/members, `sync_conflicts` rows recording what was overwritten, batch endpoints with per-row outcomes and a savepoint per row, persisted backoff ladder for the client queue | ✅ `6c429e1` |
| 4.3 | NDPR/GDPR: consent event log with the wording version, per-person export, one-tap erasure (anonymise in place), retention policy published as data, `docs/PRIVACY_POLICY.md` + `docs/COMPLIANCE.md`, privacy sheet in the app | ✅ `c094b14` |
| 4.4 | Security hardening: DB-backed account lockout with Admin unlock, audit trail of single-record reads and writes, `helmet` headers, explicit CORS allowlist, `TRUST_PROXY`, boot-time configuration refusal, `GET /security/settings`, dependency pins, `docs/SECURITY.md` | ✅ this commit |
| 4.5 | i18n: all six languages in the app (ARB or equivalent), API error codes the client can translate, date/number formatting per locale | ✅ this commit |
| 4.6 | Windows desktop: release build, Inno Setup installer with per-user option, file-system store under `%LOCALAPPDATA%` (not Roaming — the unsent queue is device state), exports to the real Downloads folder with *Show in folder*, `docs/INSTALL_WINDOWS.md`; code signing deferred to Phase 6 with SmartScreen documented | ✅ this commit |

## Phase 3 — tasks

| Task | Deliverable | Status |
|---|---|---|
| 3.0 | App shell: splash (`assets/images/app_logo.png` + "Built by Infoflex"), OTP and password login, role-aware navigation (bottom bar on phones, sidebar on Windows), palette from the logo, offline store + sync queue, error/empty/loading states, language switcher (six languages) | ✅ code + widget tests |
| 3.1 | Hierarchy management UI: tree over `/org-units` (RLS-filtered), create the level directly beneath you with its leader in one flow (`POST /org-units` then `POST /users` + `PATCH /org-units/{id}`), "no leader" flags, move a unit (`PATCH /org-units/{id}/move`) | ✅ code + widget tests |
| 3.2 | Module B — converts: New Decision form (name, phone, address, language, decision date, **mandatory consent**) usable at any level and fully offline, list with search + stage filter, detail with stage history, stage advance, promote-to-member | ✅ code + widget tests |
| 3.3 | Member register: add/edit/deactivate at any unit, CSV import (paste, per-row errors) and CSV export, duplicate-phone warning (local + server), promote convert → member, totals own + with-below | ✅ code + widget tests |
| 3.4 | Roll-up dashboards: every Master Spec KPI per level (own and including-below), stage funnel, tap-to-drill table at every level, Admin global (`/dashboards/me` = whole church) → country → region → … → parish, comparison table with totals row, CSV/Excel export | ✅ code + widget tests; global dashboard added to the API and covered by the hierarchy suite |
| 3.5 | Module C — follow-up: Today/Overdue/All list (mine or the unit's), DONE with a required outcome note, escalation pass trigger, task-kind labels matching the API ladder (Day 1 call, Day 3 pray, Day 7 visit, Week 2 check-in) | ✅ code + widget tests |
| 3.6 | Module A — tracts: library filtered by language, Admin CMS (text/slides/video, publish toggle), share to WhatsApp/SMS with a unique trackable link, share/open analytics per channel and per tract | ✅ code + widget tests |

## Phase 3 — Exit Gate record

| Gate | Evidence | Result |
|---|---|---|
| Backend: schema, RLS, all six module APIs | `npm run build`, `npx tsc --noEmit`, `npm run lint` clean; hierarchy suite **60 tests** on real Postgres (3.1–3.6, contains the new `/dashboards/children` and drill-down/roll-up equality cases) | ✅ |
| Unit tests | `npm run test:unit` — 71/71 | ✅ |
| OpenAPI + generated Dart client | workflow `OpenAPI + Dart client` — run 47939756026: spec regenerated from the compiled app with no drift, 52 models / 54 operations, `dart analyze --fatal-infos` clean | ✅ |
| API workflow | `API — lint, test, build` — run 47939750887 | ✅ |
| Flutter analyze + widget tests | `Flutter — analyze and test` — run 47939765132 (every screen test green, `--fatal-infos`) | ✅ |
| Android debug build | `Android — debug build` — run 47939769648 | ✅ |
| Android emulator: same test account signs in | `Android — emulator smoke run` — run 47939773376: APK installed, app printed `GOYE_GATE login ok=true`, dashboard screenshot captured | ✅ |
| Windows release build + sign-in gate | `Windows — release build` — run 47939777661: release `.exe` built, launched with title `Go-Ye`, `GOYE_GATE login ok=true` status file, dashboard screenshot | ✅ |
| Docker parity | `Docker — compose smoke test` — run 47939760309 | ✅ |

All runs are on `b4b2179`. Defects the gates found (and the fixes) are listed in
"Phase 3.0 client gates" below; each is now covered by a test or a CI assertion.

### What changed in the API during Phase 3 UI work

- `GET /dashboards/me` for Admin now answers the **whole church** (`level: 'global'`)
  instead of anchoring on the first country — the UI needed an honest "my numbers"
  and anchoring on one country was silently wrong. Covered by
  `phase3.e2e-spec.ts` ("Admin's /dashboards/me is the whole church").
- `POST /members/import` accepts a JSON body `{csv: "..."}` as well as multipart;
  the generated Dart client sends CSV text with no multipart encoder.
- The Dart generator now reads **both** `snake_case` and `camelCase` spellings of
  every field, because the API's raw-SQL responses use column names while computed
  aliases are camelCase (A-22). This was a real bug: models decoded null for every
  SQL-sourced field.
- `tools/check_dart_client.py` grew an app-side pass (unknown operations, unknown
  models, undeclared providers, `object.snake_case` on models, test fixtures whose
  keys no model reads). It is the sandbox's stand-in for `dart analyze`.

### Verification status

| Check | Result |
|---|---|
| `npx jest --config ./test/jest-hierarchy.json --runInBand` | **3 suites / 60 tests passing** |
| `npm run test:unit` | **71/71** |
| `npm run lint`, `npx tsc --noEmit` | clean |
| `python3 tools/gen_dart_client.py` + `check_dart_client.py` | OK (52 models, 54 operations) |
| Phase 4.4 `npm audit --omit=dev` | 5 moderate (Nest 12 major bump needed); all high findings pinned out |
| `flutter analyze --fatal-infos` + `flutter test` | ✅ CI, Flutter 3.47.8 |
| Android emulator sign-in gate (same account as Windows) | ✅ CI — app-signed-in status line from the device |
| Windows release build + sign-in gate | ✅ CI |

### Phase 4.5 — what it proves

| Gate | Result |
|---|---|
| `python3 tools/check_i18n.py` (new) | **342 keys × 6 languages**, no gaps, no placeholder drift, no dead keys |
| `python3 tools/check_dart_client.py` | OK (75 models, 69 operations, 27 error codes) |
| `flutter test test/i18n_test.dart` | ✅ CI — same assertions, plus the date pattern and code parity |
| `npm run test:unit` / hierarchy suite | 106/106 and 95/95 (error envelope now carries `code`) |
| `flutter analyze --fatal-infos` | ✅ CI |

Translating the app found three things a screenshot review would have missed: a
`const` parent (`Padding`, `SizedBox`) wrapping a child that now reads
`context.strings` — a compile error, not a visual one — five keys with no French
because they were written with double quotes, and `intl` throwing at runtime for
`pcm_NG` (no locale data) unless the locale is normalised and its data initialised.

### Phase 4.6 — what it proves

| Gate | Result |
|---|---|
| `python3 tools/check_installer.py` (new, in CI) | OK — every `Source:` exists, `OutputDir` is the folder the workflow uploads, the exe name matches `BINARY_NAME` |
| Windows job: `iscc /DAppVersion=<pubspec>` | builds `GoYe-Setup-<version>.exe`; the workflow fails if it is under 5 MB (an empty `[Files]` glob still exits 0) |
| `flutter build windows --release` + sign-in gate | unchanged from 3.0, still green |
| `test/desktop_exports_test.dart` (new) | export directory is absolute; names are dated and separator-free |
| `flutter test test/dashboard_test.dart` | a saved export can be revealed in the file manager |

Three things worth recording, because each would have shipped a wrong file:
`OutputDir=..\build\installer` resolved to the *repository* root, not
`apps/mobile_desktop/build`, so the upload step would have found nothing —
`check_installer.py` caught it before CI spent ten minutes compiling.
`%APPDATA%` is the roaming profile, which would have copied the unsent-write queue
to every machine the user signs in on; the store is `%LOCALAPPDATA%` and D-34 says
why. And the spec asked for a signed MSIX, which needs a certificate installed on
the machine before it will install anything — for a pilot that trades a SmartScreen
prompt for a certificate-distribution problem, so the installer is plain Inno Setup
with the prompt documented and signing moved to Phase 6 (D-35).

### What CI found that the sandbox could not

The 4.5 push went red on six of eight workflows. None of it was a translation
mistake; all of it was code that only a compiler can check:

| Failure | Cause | Fix |
|---|---|---|
| `flutter analyze`: 9 errors in 2 files | `final String raw = raw(key)` shadowed the method it called; `'in'` is a Dart keyword and was used as a variable name; `_intlLocale` read `localeName`/`tag` off `Strings` instead of `Strings.language`; `enterFullName` was defined twice in the const map | renamed the local `template`, the variable `wait`, read through `language`, deleted the duplicate block |
| Dart client: `List<Map>` assigned to `List<String>` | the generator mapped every non-`$ref` array as if it held objects, so `string[]` produced `List<Map<String,dynamic>>` | scalar element types get `.cast<T>()`; `check_dart_client.py` now fails on it (and the check itself had a `(type, field)` unpacking bug that made it silent until a mutation test proved it) |
| API job: 95/95 tests pass, job fails | `npm run test:cov -- --config ./test/jest-hierarchy.json` replaced the coverage config with one that does not collect coverage, so jest could not create `coverage/test-report.json`. The coverage gate had never actually run | use the coverage config; it now runs unit **and** e2e specs (231 tests, 91%) |
| Android build + emulator | compile failure inherited from the analyzer errors above | — |

The coverage gate going green exposed a real bug that no test had covered: SMTP
replies were read by attaching a listener *after* awaiting the previous reply, so a
fast server's EHLO answer landed on a socket nobody was listening to and the send
stalled for 15 seconds. The reader now owns its listener, skips `250-` continuation
lines correctly (the old `\d{3} ?` check also swallowed the final `250 text` line),
and 17 socket tests drive the whole conversation.

### The Flutter gate's last mile — five failures, three of them real

Getting `flutter analyze` clean only reached the tests. The board then went red on
five, and four of those were defects in the app or in the generator, not in the
tests:

| Failure | Real cause | Fix |
|---|---|---|
| `sync_queue_test`: first retry due in 2 min, ladder 3 long | `backoffFor(attempts)` indexed the ladder by the number of *failures*, so the first retry took the second rung (2 min instead of 30 s) and the longest delay arrived one failure early | index `attempts - 1` |
| `privacy_test`: `type 'Null' is not a subtype of Map` | the OpenAPI marks the export's `memberRecord` `nullable: true` (a convert can have no member record); the Dart generator honoured that in the field type but not in `fromJson`, which cast `null` to a map | one `is_nullable` helper drives type, constructor and decode; `check_dart_client.py` now fails on a nullable field decoded with a non-null cast |
| `messages_test`: "137.0 sent · 2.0 refused" rendered, test expected "137 sent" | the per-kind row passed API `double`s straight into the template while every other count went through `_n` | format the counts |
| `privacy_test`: `pumpAndSettle timed out` | the export sheet kept its spinner running behind the document dialog, so nothing ever settled — in a real window, a progress bar that never stops | clear `_busy` before the dialog opens |
| `messages_test`: cap warning found once, screen shows it twice | two channels allow nothing (sms at its cap, email unconfigured); the assertion was wrong, not the screen | assert twice, and say why |

Two process lessons: a failed `expect(find.text(...))` saying "Found 0 widgets"
cannot tell a typo from a screen stuck on its error branch, so the tests now dump
every visible `Text` on failure (`test/support/expect_text.dart`); and the
dashboard export sheet overflowed by 9.5 px in an 800x600 window, which is the
window a file-manager test runs in.

### The Docker gate had never passed once

`docker compose up` could not work, in any phase: the API image runs with
`NODE_ENV=production`, and `assertConfiguration` refuses to start in production on
`JWT_SECRET=dev-jwt-secret-change-me` — which is exactly the default compose
supplied. The container exited before listening, so the health wait could only
time out, and the job log lives behind a signed URL that expires, so all anyone
could see was "step 4 failed". Reproduced by starting `dist/main.js` with the
container's env and command; the fix is a 50-character compose-only development
secret, and the failing step now emits the container's last log lines and
`compose ps` as annotations. Confirmed locally: `{"status":"ok","database":"up",
"schema":true}`.

### Known gaps still open

- SQLCipher, ARB localisation and OS Downloads integration are deferred (D-18/D-19/D-23).
- The client store is not yet path_provider/SQLite: it resolves the app's private
  directory from `TMPDIR` on mobile and degrades to memory when that directory is
  not writable.

### Phase 3.0 client gates — what they actually proved (and cost)

All seven workflows are green on `b4b2179` (runs 47939750887 API, 47939756026
OpenAPI, 47939760309 Docker, 47939765132 Flutter, 47939769648 Android debug,
47939773376 Android emulator, 47939777661 Windows). Getting there surfaced defects that
only a real device or a real PowerShell differ from a jest suite:

| Defect | Why it had never been seen | Fix |
|---|---|---|
| Android app crashed before the first frame: the store path was `/goye_data` (the app's cwd is `/`, read-only) | the crash only happens on a device; the sandbox has no emulator | store directory derived from `TMPDIR` on mobile, and an unwritable store falls back to memory instead of killing start-up |
| Windows sign-in failed with "Cannot reach the server" while the API was healthy | app-side URL used `localhost`, which Windows resolves to IPv6 first, and the probe used IPv6 too | `127.0.0.1` in the gate build; `HOST` env is now honoured by `listen()` |
| `npm run build` exited 1 on Windows | the build script shelled `mkdir -p && cp`, which is POSIX-only | `apps/api/scripts/copy-migrations.js` (node, cross-platform) |
| Windows gate failed at `Start PostgreSQL` | the image has no fixed PostgreSQL layout | discover → PATH → choco → throwaway cluster in a temp dir, with per-stage annotations |
| Windows/emulator jobs probed port 3099 while the API listened on 3000 | the workflow never set the port | `GOYE_API_PORT` → `PORT` for the server, `env PORT=… node` inline (`PORT` alone is a YAML 1.1 boolean key and makes GitHub reject the file) |
| `openapi.json` drift check could never fail | `write-openapi.ts` joined one `..` too many and wrote `apps/openapi.json` | correct path, regenerated spec, new `GET /dashboards/children` |
| The Flutter job reported one exception for eight failing tests | the expanded reporter prints the first exception only | `tools/flutter_test_failures.py` publishes the JSON reporter's per-test message |

The sign-in gates no longer click screen coordinates. Both builds compile
`GOYE_GATE_EMAIL` / `GOYE_GATE_PASSWORD` in (`lib/data/credentials.dart`), sign in
once after the first frame, and write
`GOYE_GATE login ok=… status=… unit=… error=…` to the log and to
`<data dir>/gate-status.txt`; the Android script greps logcat, the Windows script
reads the status file. A shipped build has no credentials at all.

---

## Phase 4 — exit gate

| Gate | Result |
|---|---|
| API `test:cov` (unit + e2e, one coverage config) | 231 tests, 90.05 st / 77.11 br / 90.75 fn / 91.17 ln (thresholds 80/60/70/80) |
| OpenAPI + Dart client drift | green — 75 models, 69 operations, 27 error codes |
| Flutter analyze (`--fatal-infos`) + widget tests | green |
| Android debug build / emulator sign-in gate | green |
| Windows release build + sign-in gate + installer | green — exe and installer both report 0.3.0 |
| `docker compose up` → `/health` | green (first time; see D-41) |
| `tools/check_i18n.py` / `check_dart_client.py` / `check_installer.py` | all OK |

Delivery: **tag `v0.3`**. Deferred with a recorded reason: code signing (D-35),
auto-update check on launch (INSTALL_WINDOWS.md, Phase 6), SQLCipher/ARB (D-18/D-19),
printing (Phase 6).

---

## Phase 5 — exit gate

| Gate | Evidence | Result |
|---|---|---|
| 5.1 Full regression, every role | `roles.e2e-spec.ts` signs in all nine roles and checks both directions of the hierarchy; drill-down/roll-up reconciliation; `offline_sync_test.dart` over a real socket | ✅ |
| 5.2 Load test: 1M converts, 500k members, 2 s p95 | `seed-scale.ts` 113 s; `load-test.ts` 100 VUs / 60 s → 6,346 samples, worst p95 **1,191 ms**, **12/12 PASS** | ✅ at 100 VUs; 10,000 recorded as A-25 |
| 5.3 Crash + stability | `crash-reporting.ts` (API) + `crash_reporting.dart` (app); 16 API tests at 94.9%; scrub asserted against a real name, phone and JWT | ✅ |
| 5.4 Low-end usability | `lowend_layout_test.dart` — 9 roles × 3 sizes × 6 languages × 2 text scales; `android-lowend.yml` **green on a real 2 GB emulator** (no overflow, no Dart errors, no OOM); Windows window-fit arithmetic compiled and unit-checked locally, build green in CI | ✅ |
| 5.5 Pilot packages | `windows.yml` green (`.exe` + Inno Setup, sign-in gate); `android-release.yml` (`.aab` + pilot APK, verified by `verify_android_release.py`) — **refuses to build until the signing and Sentry secrets exist**, which is the designed behaviour (D-44) | ✅ workflow and verifier; artifacts need secrets — see *Known issues* |
| 5.6 `docs/PILOT_PLAN.md` | 5 parishes (city + semi-urban), 33–85 users, one real outreach, four criteria with sources, crash-free formula, daily triage | ✅ |
| 5.7 `PILOT_FEEDBACK_TEMPLATE.md` + report with the gate | per-role forms; report template with the YES/NO gate verbatim | ✅ |
| API suite | `npm run test:cov -- --ci` — **304/304, 17 suites**, 90.4 / 76.82 / 90.9 / 91.65 (thresholds 80/60/70/80) | ✅ |
| `tsc --noEmit`, `eslint --max-warnings=0`, `npm run build` | clean; 19 migrations copied | ✅ |
| `check_dart_client` / `check_i18n` / `check_installer` | all OK — 75 models, 345 keys × 6 languages | ✅ |
| `docs/phase-5-demo.md` | written, every number from a command run here | ✅ |
| `docs/INSTALL_ANDROID.md` | written for the person handing over a phone | ✅ |
| All eight workflows green on one commit | `004915b` — API, OpenAPI + Dart client, Docker, Flutter, Android debug, Android emulator, Android low-end (2 GB), Windows release | ✅ |

Delivery: **tag `v0.4`**.

**What is not green here, stated plainly.** There is no Dart SDK, Windows
toolchain or emulator in this sandbox. Every client result above is therefore CI's,
not mine: I read it from the run pages. iOS is not built at all (no macOS runner;
`ios.yml` is a documented stub). The four pilot criteria — 60-second form, 24-hour
contact, no data loss, leaders' totals — are field questions by definition, and
`PILOT_PLAN.md` §4 names the source for each.

The tag `v0.4` predates all of the fixes in *Current phase*: its commit is one on
which `flutter.yml` never passed. The phase's scope is what the tag marks; the
evidence is `004915b` and later, where all eight workflows are green together.

The Phase 5 gate itself ("pilot feedback satisfactory?") is answered by executing
that plan, not by this repository. What this phase owes is that the plan, the
packages and the evidence are complete enough for the answer to be a fact.

## Phase 6 — exit gate record

| Gate | Evidence | State |
|---|---|---|
| 6.1 IaC, backups, tested restore, alerts | `infra/terraform` (80 resources, 45 variables, two environments); `infra/scripts/test-restore.sh` exits 77 without client tools; the three restore assertions run as SQL here: 40 policies, 0 broken paths, 0 wrong depths, 0 converts visible to `goye_app` without identity | ✅ |
| 6.2 Production migrations, secure first Admin, org import | `bootstrap:admin` (password printed once, `must_change_password`), signed `pwd` claim enforced in one guard, forced-change screen + router status, `import-org-structure` (dry run: 6 rows → 24 units) | ✅ |
| 6.3 Android signed `.aab` + store pack | Keystore **not supplied** (owner-only). Everything else: `android-release.yml` refuses to build without it and names the missing secret; listing, Data Safety, content rating, feature-graphic brief, screenshots list in `docs/store/android/`; `minSdk` pinned; **`INTERNET` bug fixed** (D-50) | 🟨 **ready to submit** |
| 6.4 iOS `.ipa` + store pack | **No macOS, no Apple account — no iOS build has ever been made.** Listing, keywords, App Privacy, review notes, signing plan in `docs/store/ios/`; `ITSAppUsesNonExemptEncryption` set | 🟨 **ready to submit** |
| 6.5 Windows installer + update endpoint | `GET /releases/latest` (14 unit tests) + public e2e; updater with hand-written SHA-256 verified against three NIST vectors and `hashlib`; `UpdateBanner` with a non-dismissible required update; version stamped from pubspec. Installer **unsigned** (certificate is owner-only) | 🟨 **ready to submit** |
| 6.6 `CREDENTIALS_NEEDED.md` | Ten credentials, each with where it goes, what breaks without it, cost, and the order to buy them; two defects found while checking it (D-51) | ✅ |
| 6.7 Production smoke test | `tools/production_smoke.sh` **12/12 pass against a real `dist` API**; exits 77 when no client is attached; wired into `deploy.yml` read-only. Real-device half is manual and listed | 🟨 script ✅, devices manual |
| API suite | 339/339, 20 suites, 90.78 / 78.37 / 91.05 / 91.97 | ✅ |
| e2e suite | 172/172, 9 suites — `npm run test:e2e` bare since D-53 (it used to need six exported variables); still needs `RATE_LIMIT_*` raised on a second run in ten minutes, which the suite does to itself | ✅ |
| `tsc --noEmit`, `eslint`, `npm run build` | clean; 20 migrations copied | ✅ |
| `check_dart_client` / `check_i18n` / `check_installer` / `check_terraform` / `check_store_copy` | OK — 77 models, 364 keys × 6, 80 resources, every store field within its limit with its stated count right | ✅ |
| `docs/phase-6-demo.md` | written; every number from a command run here | ✅ |

Delivery: **tag `v0.6`**.

**The word this phase does not use: "verified".** No Dart SDK, so seven new client
files have never been compiled. No keystore, so no signed Android artifact. No macOS,
so iOS has never been built. No Windows toolchain, so the installer has never been
installed, upgraded or uninstalled. No AWS account, so `terraform apply` has never
run. Each of those is written into the document that covers it, next to the thing it
would have proved.

## Phase 7 — Training & Adoption (in progress)

Sliced so each task is small enough to be reviewed and reverted on its own. A task is
"done" here only when its own gates are green; the phase exit gate is at the end.

| Task | What ships | State |
|---|---|---|
| 7.1 Onboarding tour, contextual help, Help & Support | `Tours` (four role tours, resolved per role), `TourScreen` (a top-level route, per-user-id seen flag), `HelpScreen` (five topics, WhatsApp/Call with clipboard fallback), helpdesk number via `--dart-define`; `shell-help` in the sidebar and the phone overflow | ✅ |
| 7.2 Nine user guides (PDF) | `docs/training/guides/` — nine A5 PDFs generated from `tools/gen_training_guides.py`, each teaching add-a-convert, add-members and read-your-dashboard at that level, with the demo account on page one | ✅ **without screenshots** — eight labelled placeholders until `TAKE_SCREENSHOTS.md` is executed |
| 7.3 Video scripts + storyboards | `docs/training/VIDEO_SCRIPTS.md` — five scripts of 2:00–2:40 with shot-by-shot storyboards, the narration timed to be read aloud, production notes, and the five-language translation slots; `test_training_guides.py` rejects an invented screen in a script | ✅ scripts; recording needs a phone, a quiet room and five speakers — ⬜ |
| 7.4 Train-the-trainer pack | `TRAIN_THE_TRAINER.md` (two-day outline of 33 slides, twelve exercises with the answer the screen should show and why), `QUICK_START_CARDS.md` (one card per role), `ONBOARDING_CHECKLIST.md` (new parish, before/during/first month) | ✅ |
| 7.5 Helpdesk runbook | `docs/training/HELPDESK.md` — the same five questions the app answers, escalation path, response-time targets | ✅ |
| 7.6 Demo/training environment | `demo-tenant.ts` (nine accounts, `DemoTrain2026`, resettable, `NODE_ENV` guard) + 128 follow-up tasks + `DEMO_ENVIRONMENT.md` | ✅ |

### 7.1 — what CI proved, and what it did not

The first push of 7.1 was red on three workflows within minutes, and every failure was
real:

* `language.dart` did not compile — unescaped French and Igbo apostrophes (D-58). The
  `check_i18n` gate had passed the file.
* The five leader levels got no tour: `Tours.leader.role` was `'*_LEADER'` (D-58).
* The tour never appeared at all. `GoRouter` drops a redirect to the location it is
  already on, so `splash → /dashboard → /tour` bounced back (D-55).
* The tour and help screens were registered inside the `ShellRoute`.

**What is green, from CI, at `dbd1fd4`:** every workflow that was dispatched —
Flutter — analyze and test, Android — debug build, Windows — release build, API —
lint/test/build, OpenAPI + Dart client, Docker — compose smoke test, Infra. Those
results are from the run list, not from this sandbox; there is still no Dart SDK
here, so nothing in this phase has been compiled locally at any point.

`Android — low-end usability` and `Android — emulator smoke run` are dispatched by
the Android workflow and did not report a conclusion on this commit; they are listed
in the phase exit gate rather than claimed here.

### 7.6 — what was run here, and where

`seeded 126 units, 255 users, 252 converts, 252 members` then `128 follow-up tasks`,
against a local Postgres on `:5433`. Five of the nine accounts were then used to log
in to a real `dist` API and read `GET /dashboards/me`: Admin 252 total, country leader
126, parish pastor 2 — the visibility rule, measured rather than described.

That database did not survive a rebuild of the sandbox, so those figures are the run
recorded above and in `docs/phase-7-demo.md` §3 rather than something re-runnable
here. What is re-runnable on the final tree was re-run on it: `demo-tenant --list`,
the `NODE_ENV=production` guard (exit 2), and the unreachable-database path (exit 1
with a message — see the `AggregateError` fix in §7.6's script).

The API suite is **179** tests, 13 suites, at the end of the phase — 176 when the demo
tenant landed, plus the three that pin down that error message.

### The phase exit

`docs/phase-7-demo.md`, tagged **`v0.7`** on `9cae546`. Seven CI workflows green on
that commit: API, OpenAPI + Dart client, Flutter, Android, Windows, Docker, Infra.
Android failed once on `ca46a26` with a Maven Central `429` and passed unchanged on a
re-run; that is written down in the exit document rather than quietly re-run.

---

## Phase 8 — Monitoring, Evaluation & Continuous Improvement

### 8.1 — KPI dashboard and quarterly/annual reports

**Status: complete.** Endpoint, definitions, tests, and the Directorate screen.
What is *not* delivered — a PDF export — is stated at the end of this section
rather than left to be discovered.

**What it does.** `GET /kpis/report` (Admin-only, which is how the Directorate
reaches it) returns one report for a period — `?quarter=2026-Q1`, `?year=2026`, or
`?from=&to=` — globally or narrowed with `?countryId=`. It carries the figures the
brief names: tracts shared *and opened*, decisions recorded, % contacted within
24 hours, follow-up completion against its 60% target, % baptised and % planted
within six months, neglected converts, active soul-winners, parishes onboarded
against parishes total, and total converts and members **per country and per
region**. `GET /kpis/report/export?format=csv|xlsx` returns the same numbers as a
file.

Periods are refused rather than guessed: a missing parameter, an unparseable
quarter or a window that runs backwards is a `400`. A report that silently
defaults to "this quarter" looks right while being about the wrong months.

**Definitions.** `docs/KPI_DEFINITIONS.md` defines every figure, names its table
and its denominator, and gives the reasoning where the obvious definition is the
wrong one. The one target the brief states (60% follow-up completion) is judged
`met`/`not met` in the response; the other figures carry no target, because a
target nobody set would make the report about its author (D-33).

**Verification — three real bugs found by running the SQL, not by reading it.**

The service spec passes 16 tests with no database, but the SQL is where this
task's mistakes were. `apps/api/test/kpi-probe/` extracts the three statements
from `kpis.service.ts` (so there is one copy of each) and runs them against a
fixture whose every expected figure is derived by hand in `seed.sql`'s comments.
It found:

1. **The 24-hour window was midnight-bounded.** `decision_date + interval '24
   hours'` is midnight *of the decision day*, so a call at noon the next day was
   outside a window it belonged in. The first fixture run reported 2 of 13
   contacted where the hand count said 5.
2. **Six-month stage rates were bounded by the reporting period.** A convert who
   decided in February and was baptised in April counted in neither — the report
   said 0% where the figure was 15%. Six months from 28 March ends in September,
   so restricting the stage change to the quarter undercounts every late-quarter
   convert by construction (D-32).
3. **"Parishes onboarded" answered a different question.** It counted the parish a
   convert was *assigned to*, not the parish that registered them, so an area
   leader's registration read as a parish using the app (A-28).

After the fixes every figure on the fixture matches its hand-derived value, and
deliberately breaking the SQL (`count(*) + 1`) makes the probe fail — so it is
catching regressions rather than agreeing with whatever it is given.

**The probe runs in CI** (`.github/workflows/api.yml`) against Postgres 16 with
the real `ltree` extension. Locally it runs in a separate schema with `text` and
one `<@` operator standing in for `ltree`, because this sandbox's PostgreSQL has
no contrib extensions — that substitution is stated in the probe's own comments
and in `docs/KPI_DEFINITIONS.md` rather than hidden.

**What was run on this tree.**

| Check | Result |
|---|---|
| `tsc --noEmit` | clean |
| `eslint src/kpis src/common/api-models.ts src/app.module.ts` | clean |
| `npx jest` (whole API suite) | **195 passed, 14 suites** (179 at the end of Phase 7, +16 for the KPI service) |
| `test/kpi-probe/run.py` against PostgreSQL 16.2 | every figure matches the fixture |
| `tools/check_dart_client.py` | 84 models, operations consistent |
| `tools/check_dart_symbols.py` / `check_i18n.py` | 54 lib + 25 test sources; 416 keys × 6 |
| Seven CI workflows on `83a286e` | all green (API, OpenAPI + Dart, Flutter, Android, Windows, Docker, Infra) |
| Nine CI workflows on `a332631` | all green, including the three Android jobs and Flutter |

The first push failed OpenAPI + Dart twice, and both failures were real: the
committed `openapi.json` did not contain the two new routes, and after
regenerating it the committed Dart client did not contain the seven new models.
Both are checks that exist to catch exactly this, and both were fixed by
regenerating rather than by hand-editing the generated files. The second failure
also confirmed something worth having: `KpiTargetModel.target` and `.met` are
generated as nullable, so the three figures without a target can say so instead
of defaulting to a number that looks like a target.

**Known limitations, stated rather than implied.**

- **No PDF export.** The brief says "PDF/Excel"; Excel is delivered as CSV and as
  SpreadsheetML `.xls`, matching the existing dashboard export (D-20). A PDF
  library cannot be fetched in this build environment — the same limit that
  shaped D-16 — so PDF is not delivered and is recorded as A-29 rather than
  described as done.
- **The 24-hour figure is approximate** because decisions are stored as a date
  with no time (A-27, D-31). The rule used is documented, and the stricter rule
  was measured against it (15% versus 38% on the fixture) rather than chosen by
  assertion.
- **Totals are read from the `unit_stats` cache**, so the report and the dashboard
  agree by construction but share the cache's staleness, bounded to one hour
  (D-30).

### 8.1 — the report screen

`/admin/kpi`, Admin-only, in the nav under "More" with the other Admin screens and
covered by a step in the Admin tour, so a Directorate user meets it rather than
hearing about it. It opens on the current quarter, switches between quarter and
year, narrows to one country and widens back, and exports the same period it is
showing. Every figure is a tile with a plain-language note; the 60% follow-up
target is drawn on its tile and coloured by whether it was met.

**Seven defects were found by running it, not by reading it.** The first four came
from CI's analyzer, the last three from CI's widget tests — this sandbox has no
Dart SDK, so neither could be run here, which is why CI is the compiler of record
for this screen:

1. The named constructors on `KpiPeriod` left `countryId`, `from` and `to`
   uninitialised — a hard compile error, reported independently by both the
   Flutter and Android builds.
2. `FutureProviderFamily` is not a type in riverpod 3; the family provider is
   left to inference.
3. A doc comment claimed the provider used `future`-watch when it used `watch`.
4. An unused import.
5. **A note read "31.0 opened".** The API sends JSON numbers, which Dart reads as
   `double`; the tile rounded its own numeral but the sentences around it did
   not. A report that says "31.0 tracts" is one nobody trusts with the rest.
6. **The exported file was named from the picker, not the report.** Opening the
   screen in December defaults to Q4; exporting a Q1 report produced
   `goye-kpi-2026-Q4.csv` holding Q1's numbers. It is now named from the report's
   own label.
7. **The targets dialog labelled figures with API keys** — `followupCompletionPct:
   60%` — and now uses the same words the tiles use.

Two test bugs were also real: `find.text` does not match `KpiTile`'s `Text.rich`
numeral, and the country filter sits below the fold, where a tap silently does
nothing without `ensureVisible`. A third was the fixture lying — it answered
"2026 Q1" whatever quarter was asked, which made defect 6 look like a test
problem at first.

**The API's query parameters were missing from the spec entirely.** `PeriodQuery`
had validators but no `@ApiPropertyOptional`, so the generated Dart client
exposed `kpisControllerReport()` with no arguments: a report the app could only
ask for "now". The same omission is why `/dashboards/export` still documents no
parameters — found while fixing mine, not fixed yet, and recorded here rather
than quietly left.

Tests: `KpiPeriod`'s quarter boundaries and equality (the report provider keys on
it, so two periods comparing equal would show one country's figures under the
other's label), Admin-only destination, no fifth bottom-bar item, the quarter
actually requested, the target on its tile, no-target handled, country narrowing,
export contents and name, and a failed request shown as an error rather than as
a report of zeros — the one failure that looks like success.

**Still not delivered: PDF.** A-29 stands.
### 8.2 — Operational monitoring

**Status: complete.** Two endpoints, 35 tests, and the measurements that shaped
them. Nothing here is described as working that was not run.

**CI: all seven workflows green on `aeb3294`** (API, OpenAPI + Dart client,
Flutter, Infra, Docker, Windows, Android), read from the run list rather than
asserted. `jest` is 230/230 in 16 suites; `tsc` and `eslint --max-warnings=0` are
clean; `openapi.json` is 65 paths and 89 schemas.

**What it does.** `GET /metrics` returns Prometheus text exposition
(`text/plain; version=0.0.4`, `cache-control: no-store`): process up, uptime,
total requests, a per-route latency histogram over the 11 Prometheus default
buckets, and an error total per route. `GET /operations` (Admin only) returns one
report whose sections are database health, queue health and SMS/WhatsApp spend
against the per-channel monthly caps, each graded `ok`/`warn`/`critical`, with the
top-level status the worst of them. `?windowHours=` is bounded to 1–720 and
defaults to 24.

**Two findings came from running it, and both changed the code.**

1. **The interceptor alone under-reported.** Nest interceptors see requests the
   router handled; Express answers an unknown path *itself*, before the router
   runs. Scraping a live server and then making one request to a missing route
   moved `goye_requests_total` by 1 — the scrape — not 2. Unmatched traffic, which
   is where a typo'd client endpoint and most scanning traffic lives, was invisible.
   Fixed with a middleware that records **only** unrouted requests, so nothing is
   double counted; the fix was then measured: in a clean window two 404s, one
   `/health` and one scrape produced exactly `unmatched +2`, `/health +1`,
   `/metrics +1`. A test pins each half of that rule.
2. **The exposition was parsed by a real Prometheus client**, not merely eyeballed.
   `prometheus_client.parser` accepted all five families, so the format is
   right rather than approximately right.

Two of my own test expectations were wrong and were corrected against arithmetic
rather than against the code: the p95 of a fixture that is 95×0.02 plus 5×3
seconds is 0.025 (a bucket boundary), and a projection that a budget will be
exhausted this month must be `null` when it plainly will not.

**What it deliberately is not.**

- **No Prometheus or Grafana.** Neither is installable in this build environment,
  so `/metrics` is served by the API process. The exposition format is the
  standard one, so pointing a real scraper at it later needs a config file, not a
  code change. Recorded as D-59.
- **Counters are per instance and reset on restart.** A restarted replica starts
  from zero, which is normal for a counter but means a dashboard must use
  `rate()`/`increase()` and never the raw value. Recorded as A-30.
- **"Queue health" is the sync outbox, not a job queue.** This system has no job
  queue — synchronisation is the only queue-like thing — so the report describes
  `sync_events` and `sync_conflicts` rather than implying a scheduler that does
  not exist.
- **`/metrics` is unauthenticated.** A scraper has no account, and the payload
  carries no personal data: labels are route *patterns* and methods, never URLs,
  user ids or query strings. A path parameter cannot become a label, so the
  cardinality is bounded by the number of routes. Recorded as D-60.
- **The full schema could not be migrated in this sandbox** — see the note under
  Phase 5's environment section: this PostgreSQL build has no `ltree` and no
  `btree_gist`, so `org_units USING gist (path)` cannot be created and the spend
  and health queries were not executed against a real database here. The live
  check above proves routing, auth and exposition, which need no schema; it is not
  evidence that the SQL in `operations.service.ts` returns the right rows, and the
  section does not claim otherwise. Running it is a CI/deployed-instance job.

**Tests (35 across `monitoring.spec.ts` and `metrics.middleware.spec.ts`).** Bucket
boundaries and p95 arithmetic; the histogram's cumulative shape; label escaping;
route patterns not concrete paths; unmatched-only recording and no double
counting; errored requests; the worst-of status; every threshold's edges; spend
projection including both `null` cases; cap lookup per channel; window bounds; the
Admin-only guard.

### 8.3 — Feedback, feature requests, and the release process

**Status: complete.** API, the three client screens, the release documentation and
the changelog. What is *not* delivered is stated at the end of the section rather
than left to be discovered.

**API.** Nine routes:

| Route | Who | What |
|---|---|---|
| `POST /feedback` | any signed-in user | send a message, categorised |
| `GET /feedback/mine` | any signed-in user | your own messages, with Admin's reply |
| `GET /feedback/inbox` | Admin | everything, unhandled first, with counts |
| `PATCH /feedback/:id` | Admin | record the status and the reply |
| `GET /feature-requests` | any signed-in user | the log, most-wanted first, your vote marked |
| `POST /feature-requests` | any signed-in user | propose an idea |
| `POST`/`DELETE /feature-requests/:id/vote` | any signed-in user | vote, or take it back |
| `PATCH /feature-requests/:id` | Admin | decide, and name the release when it ships |

The access rule lives in the database (migration `021_feedback.sql`), not only in
the controller: a user reads their own messages and Admin reads the inbox, so a
route added later cannot accidentally widen it.

**The migration was executed, not merely reviewed.** It ran against a real
PostgreSQL 16 in this sandbox, and four deliberate failures were induced to prove
the constraints actually fire: an over-length body and an empty body each violate
the length CHECK, an unknown category violates its CHECK, a second vote by the same
user is rejected by the vote table's primary key, and the `updated_at` trigger fires
on update while a *different* user's vote is accepted. This migration needs no
`ltree` GiST opclass, so unlike the full schema it could be tested here.

**That test caught a real bug in my own first draft.** I had tried to enforce "one
vote per user per idea" with a unique index on `feature_request (user_id, id)`. It
can never fire — `id` is the primary key, so no two rows could collide whatever the
user. The constraint needs a table where the (idea, voter) pair can repeat, so votes
became rows in `feature_request_vote` and the count is recomputed from it rather
than incremented. A double tap cannot drift the number, which an increment would.

A second defect was caught by the repository's own checker:
`check_dart_client.py` refused `/feature-requests/{id}/vote` because the spec
declared **both** 200 and 201 — Nest defaults a `POST` to 201 and I had also
declared `@ApiOkResponse`. Voting is idempotent and creates nothing at a new
location, so it is now explicitly `@HttpCode(200)`.

**Documentation: `docs/RELEASES.md` and `CHANGELOG.md`.** Cadence (monthly minor,
patch from the release tag for hotfixes), what "green" means before a release (all
twelve workflows reported, with each one named), the step-by-step cut, the hotfix
path, the changelog rules, and what each version component means. Every path and
workflow name it cites was checked against the repository; the workflow table names
the twelve real display names, and the trigger behaviour of `android-release` and
`deploy` was read from the files rather than assumed.

**Writing those docs found a real defect, which is recorded rather than fixed here.**

- `apps/mobile_desktop/pubspec.yaml` still reads **`version: 0.5.0+5`**, last bumped
  at Phase 6.5 (`e57d6f0`). Phases 7 and 8 changed the product and never changed
  that line, so the app reports itself as 0.5.0 — including the version stamped into
  any feedback message — while the code is at Phase 8. The `/releases/latest`
  catalogue defaults still name `0.5.0`/build `5`.
- **There is no `v0.5` tag.** Tags run `v0.4` → `v0.6`; the `v0.5` milestone
  (Phase 6 pilot readiness) was completed and recorded in this file but never
  tagged, so a hotfix for that milestone has nothing to branch from.

Nothing compared those three sources, which is why they drifted. `docs/RELEASES.md`
states the fix (bump the line, decide about a retroactive `v0.5`, add a CI check)
and recommends **against** the retroactive tag — a tag added months later claims the
build was released then, and it was not. Until the bump lands, **no artefact built
from this repository should be trusted to report its own version**.

**Not delivered, and named so it is not discovered later:** the in-app feedback
button and the Admin inbox screen (next slice); no PDF export (A-29); the API has no
version endpoint, so `docs/RELEASES.md` records that a support conversation cannot
start with "which server version" — the cheap fix is a `version` field on `/health`,
which already exists and is already public.

Tests: 254 passing in 17 suites (24 new for feedback). `tsc` and
`eslint --max-warnings=0` clean; `openapi.json` is 72 paths and 93 schemas;
`check_dart_client`, `check_i18n` and `check_dart_symbols` all OK.

### 8.3 — the client half

Three screens, wired into the navigation for the roles that can use them:
`/feedback` (send a message and see the office's reply), `/feature-requests` (the
log, votable by everyone) and `/admin/feedback` (the Admin inbox). Feedback and the
idea log sit in "More" rather than taking a bottom-bar slot from the daily work
(A-23); the inbox is Admin-only, like the other consoles.

**Two defects were caught by the repository's own checkers before CI ran.** I used
snake_case fields (`m.admin_note`, `idea.shipped_in`) on generated models that are
camelCase — `check_dart_symbols.py` caught it, and nothing else would have until the
Dart compiler ran. And I declared the inbox provider as `FutureProviderFamily`, the
riverpod 2 class that riverpod 3 removed: the exact mistake 8.1 paid a CI cycle for,
repeated because I wrote it before checking how the neighbouring file declared its
family.

**Following the client through the generated code found a third, in the API.** All
eight feedback and feature operations returned `dynamic`, because their responses had
no `type:` — structurally valid, useless to a caller. They now carry models, so a
screen cannot mistype a field without the compiler saying so. 17 untyped operations
went to 8; the rest are pre-existing and untouched by this phase.

**CI found one real layout bug, and this is the check the sandbox cannot perform.**
`flutter analyze` passed — the Dart is sound — but every widget test that rendered
the idea list failed: a 48dp `IconButton` stacked over its label in a `ListTile`'s
`leading` slot overflows by 8px. The control is now a compact pair in `trailing`.
The tests were right and the screen was wrong.

**CI on `eee46e2`, as reported:** API, Flutter, OpenAPI + Dart client, Docker,
Infra, Windows, Android(debug) and Android(low-end) all **success**.

Two things are recorded rather than smoothed over:

- The **first** run of `Android — emulator smoke run` on this commit **failed**, with
  `A problem occurred configuring project ':gradle'` — and the step before it, the
  APK build, had succeeded. That same workflow passed on the immediately preceding
  commit. A re-run of the workflow, dispatched by hand on the same SHA, **succeeded**.
  So it is a flake in the Gradle configuration step, not a regression in this work —
  but it is written down because "green" on the second attempt is a different fact
  from "green first time", and a flaky gate teaches people to re-run until it passes.
- `iOS` and `Deploy` did not run: `iOS` needs a macOS runner dispatch and `Deploy`
  runs on `main`. Nothing here claims they passed.

**Tests: 21 new widget tests** (`test/feedback_test.dart`), covering: both new
destinations offered to every role and the inbox to Admin only; the chosen category
and typed words actually posted (with a non-default category, so a screen that always
sends `bug` fails); an empty message refused without calling the server; a failed
send reported rather than shown as success, with the words left in the box; the
office's reply visible on your own message; counts read from the one response that
also supplied the list; the filter reaching the server rather than hiding rows; a
reply saved as `answered` with its note; a failed inbox not looking like an empty
one; the vote count rounded (the 8.1 "31.0" defect class); vote and unvote following
the server's own state; a shipped idea naming its release; a title too short refused
before the round trip; and the enum-to-wire mappings pinned against the API's lists.

**CI: all seven push-triggered workflows green on `94c4200`** — API, OpenAPI + Dart
client, Flutter, Docker, Infra, Windows, Android. The other five
(`android-emulator`, `android-lowend`, `android-release`, `ios`, `deploy`) do not
run on a branch push and **did not report for this commit**, so nothing here claims
they passed; `docs/RELEASES.md` requires them for a release, and no release was cut.

### 8.4 — Maintenance runbook

**Status: complete.** `docs/MAINTENANCE.md`, 12 sections. Every figure in it was read
from the repository, not remembered, and each one is cited to the file it came from.

Covered as the brief asks: backups and restores (retention, multi-AZ, the four ways a
restore goes wrong), key rotation, dependency updates, adding a country, onboarding a
parish, data-removal requests, and the annual independent security audit checklist.

**Three things were found while writing it, and two are corrections to existing docs.**

1. **`COMPLIANCE.md` §7.3 is wrong about a breach procedure.** It says rotating
   `JWT_SECRET` makes "all sessions die immediately". It does not: `JWT_SECRET` signs
   the *15-minute access token*, so a client holding a valid refresh token has a new
   access token within seconds. Refresh tokens are looked up by `sha256(token)`, an
   HMAC keyed by **`TOKEN_PEPPER`** (`auth.tokens.ts`). So in an incident, rotating
   only `JWT_SECRET` buys about fifteen minutes. Both must be rotated.
   This is the kind of defect that only surfaces by reading the code against the
   document, and it is in the one section nobody rehearses. Recorded as D-66 and
   listed in the runbook's §10 as an owed correction rather than silently edited into
   a document another phase signed off.
2. **My own audit brief first listed the public routes incorrectly.** I wrote
   "`/health`, `/t/:token`, `/metrics`" from memory; enumerating `@Public()` in the
   source found five controllers — `auth` and `releases` were missing. A security
   brief that tells an auditor where to look, and gets the list wrong, is worse than
   one that says "find them". Corrected before committing.
3. **There is no Dependabot or Renovate configuration** in the repository. The
   dependency section says so plainly and describes the manual monthly pass, rather
   than implying an automation that does not exist.

**Thresholds are in the document as numbers, not names.** A runbook that says "over
the warn threshold" is useless under pressure; it now says 200 ms / 1000 ms for
database latency, 5% / 20% for sync conflicts and 80% / 100% for spend, each with the
`THRESHOLDS` constant that holds it, so the doc and the code can be compared.

**One limitation is stated where it matters most.** The erasure procedure (§6.2)
says explicitly that a free-text feedback message or admin note naming a person is
**not** covered by the automated erase, and that a complete erasure is a manual read.
A runbook that claimed otherwise would be a false assurance about personal data.

### 8.5 — The System Bible

**Status: complete.** `docs/SYSTEM_BIBLE.md`, 13 sections: what the system is, the
architecture, the hierarchy and the one rule, the data model (all 25 tables, grouped
by purpose), roles, every API module, the three clients, background behaviour,
security as built, where every credential lives, the build steps for each platform,
an index to the runbooks, and a single table of known limitations.

**Every count in it was checked, and two of my own were wrong when I wrote them.** I
first wrote "17 modules, 17 controllers" from the shape of the directory listing;
counting `app.module.ts` showed **19 modules and 19 controllers**, with `HealthController`
registered directly rather than through a module. The table count (25) and the
i18n key count (487) were verified the same way. This document is the reference people
will trust without re-reading the code, so a plausible number is worse than no number.

**What it states plainly rather than neatly:**

- **iOS compiles and tests; it has never run on a device and has never produced a
  signed artefact.** `ios.yml` builds on a macOS runner, which proves the code
  compiles — not that the app works on an iPhone. The TestFlight entry in
  `/releases/latest` has never been exercised.
- **No production deployment exists**, because ten of the credentials in
  `CREDENTIALS_NEEDED.md` are unsupplied. The Bible says so in §10 rather than
  describing a deployment process as if it had been run.
- The **device store is not encrypted** (A-20), the **app reports 0.5.0** (A-31), and
  **`COMPLIANCE.md` §7.3 is wrong about `JWT_SECRET`** (D-66) — each in the known
  limitations table, each pointing at where it is argued.

The credential section lists **where** each secret lives and never a value, and says
the thing worth saying once: there is no secret in this repository, and if you find
one that is an incident.

### 8.6 — The final report

**Status: complete.** `docs/FINAL_REPORT.md` maps every feature named in
`proposal.pdf` and `soulwinning.png` to where it was delivered, with test evidence,
known limitations and a recommended roadmap.

It follows the flowchart's own structure — Module A (tract sharing), B (convert
journey), C (follow-up reminders) — and then its Phase 1–8 boxes, so a reader can put
the two documents side by side.

**Every count in it was checked against the repository:** 72 paths / 84 operations / 97
schemas in `openapi.json`, 25 tables, 255 API tests in 17 suites, 21 feedback widget
tests plus 25 Flutter test files, 487 i18n keys × 6 languages, 70 decision entries.
Three of my own first-draft figures were wrong (I wrote "72 routes", "66 decisions" and
"27 test files") and were corrected by counting.

**Two claims were weakened after checking, and one was strengthened.**

- I first wrote that automatic parish assignment is "not implemented". Reading
  `DECISIONS.md` found **D-22**, a deliberate decision: the form suggests the parish
  nearest the caller *within their subtree*, because no location plugin is in the
  dependency set. That is a considered substitution for the proposal's "nearest to the
  convert's home", not a gap — and I then confirmed the suggestion exists in
  `convert_form_sheet.dart` rather than trusting the decision record alone. The report
  now says "delivered, but differently from the proposal's wording" and the roadmap
  item is the GPS version, framed as a privacy decision rather than a missing feature.
- I nearly recorded follow-up task creation as missing because `INSERT INTO
  followup_tasks` appears only in the follow-up service and the demo seed. Searching for
  the caller instead found `converts.service.ts:368`, which schedules the Day 1/3/7
  ladder **inside the convert's own transaction**. So a convert can never exist without
  its ladder, and the report says so.

**The report's headline is honest about the two things that are not done.** It has not
been deployed (ten credentials unsupplied) and has not run on an iPhone. Both are in
the first paragraph, the limitations table, and the roadmap's first two items — rather
than buried in a phase that "completed".

**Success metrics against the proposal's own §7:** eight of nine can be produced today
from `GET /kpis/report`; "cost per soul followed" is **partial** because the spend and
the convert count both exist but are not divided. That is recorded as a missing
division, not missing data.

### 8.7 — Final verification

**Status: complete as a record of what was actually run; the brief's full list cannot be
executed in this sandbox, and that is stated rather than glossed.** New document:
`docs/PHASE_8_VERIFICATION.md`.

**Executed here, this session:** 255 API tests in 17 suites; `tsc` clean; `eslint`
clean; OpenAPI 72 paths / 84 operations / 98 schemas; Dart client regenerated and all
three structural checkers green; 487 i18n keys × 6 languages; migration `021` against a
real PostgreSQL 16 with its constraints made to fail on purpose; and a live API serving
`/metrics` (parsed by a real Prometheus client) and refusing `/operations` with 401.

**Not executable here, and why:** the hierarchy suite and the load test need a fully
migrated schema, and this PostgreSQL has no `ltree`/`btree_gist` (recorded in 8.2 after
an attempt); Flutter analysis and the Android/Windows smoke tests need a Dart SDK, an
emulator and a Windows runner. All of those run in CI and are green — the hierarchy
suite against a real `postgres:16` service container, covering eleven assertions, the
last of which is that **dashboards equal SQL ground truth**.

**The cross-client question, answered precisely.** CI builds Android and Windows with
the shared gate account against a real seeded database, and both assert
`GOYE_GATE login ok=true status=signedIn unit=<uuid>`; the gate line is printed from
`lib/main.dart`, which is the same code on both platforms. That proves both clients
authenticate and resolve the same unit against the same database. It does **not** prove
every screen renders the same figures — it is a smoke gate, not a visual diff — and the
verification document says so rather than claiming more.

**iPhone is not verified in any form.** `ios.yml` contains **zero** `GOYE_GATE`
defines; it compiles and runs unit tests and has never signed in against a backend on a
device. `docs/PHASE_8_VERIFICATION.md` §5 lists the four steps needed to close it and
who owns each.

**The load test now has real figures, and they are not the brief's.** Measured
2026-12-10 against the full 1M-convert / 500k-member fixture on a 2-vCPU box
(`docs/LOAD_TEST_RESULTS.md`): **100 users p95 173 ms**, **1,000 users p95 1.9 s**
(both pass, the second with almost no headroom), and **10,000 users failed** — pool
exhaustion at `DbService.asUser`, p95 19 s, ~20,000 500s. The 10,000-user target is
therefore **not met**; it needs several API processes and a larger `max_connections`,
which is a deployment sizing decision (item 2 of `docs/OWNER_ACTIONS.md`). A-25 stays
open and is now sharper than when it was written.

## Phase 8 — exit gate record

| Gate | Evidence | State |
|---|---|---|
| **8.1** KPI dashboard; quarterly/annual export | `GET /kpis/report` + `/export` (**CSV, SpreadsheetML, PDF**); the `/admin/kpi` screen with the 60% target judged on its tile and a format sheet naming what each format is for; `docs/KPI_DEFINITIONS.md`; KPI SQL verified by `test/kpi-probe/` in CI against a real PostgreSQL (Q1 2026 fixture: 38% within 24h, 75% completion, 15 baptised, 8 planted). **PDF delivered at the Phase 8 close, withdrawing A-29** (D-74) — `pdfkit`, rendered server-side, judged target in green/red, no personal data | ✅ 22 tests |
| **8.2** Operational monitoring, cost/usage caps | `GET /metrics` (Prometheus 0.0.4) and `GET /operations` (database / sync queue / spend, worst-of status). Verified live: exposition parsed by a real Prometheus client, `/operations` 401 unauthenticated. **A 404 counted by nothing** was found and fixed by measurement. No Grafana, no pager (D-59) | ✅ 35 tests |
| **8.3** Feedback, feature log, release cadence | 9 API routes + 3 screens; migration `021` executed against PostgreSQL 16 with four induced failures all rejected; `docs/RELEASES.md`, `CHANGELOG.md`. 9 new API routes were each given a response model (D-70: a later audit found the
pre-existing "8 operations return `dynamic`" list named seven that had no JSON body to
type, and one — consent — that was genuinely untyped). Layout overflow found by CI, not by reading | ✅ 45 tests |
| **8.4** `MAINTENANCE.md` | Backups (30/7-day PITR, multi-AZ), restore, both keys and what each ends, dependencies (no Dependabot — stated), new country, new parish, data removal, audit brief | ✅ |
| **8.5** `SYSTEM_BIBLE.md` | 13 sections; 25 tables, 19 modules, 19 controllers — each counted, not recalled; credential *locations* only | ✅ |
| **8.6** `FINAL_REPORT.md` | Every proposal §7 metric mapped (8 of 9 producible, cost-per-soul partial); Modules A/B/C against the flowchart; roadmap ordered by risk removed | ✅ |
| **8.7** Final verification | `docs/PHASE_8_VERIFICATION.md`: 274 tests, tsc, eslint, OpenAPI 72/84/98, three Dart checkers, i18n 491×6, live `/metrics`. **The hierarchy suite now runs locally** (Phase 8 close: PostgreSQL 18 with `ltree`/`btree_gist` from `embedded-postgres`), and **the load test ran for real** — see `docs/LOAD_TEST_RESULTS.md`. iOS: `ios.yml` is complete and credential-gated but **has never produced a signed build** | 🟨 one leg outstanding, documented in `docs/OWNER_ACTIONS.md` |
| API suite | **274/274, 19 suites** | ✅ |
| `tsc --noEmit`, `eslint --max-warnings=0`, `npm run build` | clean | ✅ |
| `check_dart_client` / `check_i18n` / `check_dart_symbols` | OK — 98 models / 84 operations; 491 keys × 6; 59 lib + 27 test files | ✅ |
| CI on `76cd0e7` | API, OpenAPI + Dart client, Flutter, Docker, Infra, Windows, Android — **seven green** | ✅ |
| CI on the tag `v0.8` (`3ba62ae`) | The same seven green, plus `Android — pilot release`, which **failed by design**: it refuses to build a pilot artefact without `GOYE_SENTRY_DSN`, naming the missing secret. That is the D-44 guard working, not a regression — and it is the one workflow a tag triggers that a branch push does not | 🟨 guard correct, secret unsupplied |
| `docs/phase-8-demo.md` | written; every figure from a command run here | ✅ |

Delivery: **tag `v0.8`**.

**The word this phase does not use: "verified", for the parts that were not.** The
hierarchy suite and the load test need a fully migrated schema and this PostgreSQL has
no `ltree` — attempted in 8.2 and abandoned with the reason; both are green in CI or
outstanding, and `PHASE_8_VERIFICATION.md` names which. iOS has zero `GOYE_GATE`
defines and has never signed in on a device. Nothing is deployed, because ten
credentials are unsupplied. The app still reports version 0.5.0 (A-31).

Three real defects were found by *running* things rather than reading them, and are the
reason this phase is worth more than its documents: a 404 counted by nothing (8.2), a
vote constraint that could never fire (8.3), and a `JWT_SECRET` rotation that does not
end sessions, in the one procedure nobody rehearses (8.4, D-66).

## Phase 8 — post-close: the version drift is fixed

A-31 was recorded during 8.3 as a defect whose "fix belongs to the release that closes
Phase 8". Phase 8 is closed, so leaving it open would have made that sentence false.
It is now fixed, and the fix is guarded.

**What changed.** `pubspec.yaml` was `0.5.0+5`, last touched at Phase 6.5; it is now
`0.8.0+8`. Four other places stated a version and all now agree with it: the
compiled-in `GOYE_VERSION` default in `data/updater.dart`, the dead-but-promised
`GoYeStrings.version`, and the API's three `RELEASE_*_VERSION` fallbacks. The three
fallback **build numbers** moved from 5 to 8 as well — a fallback lower than pubspec's
would make Play reject the upload *after* the artefacts were built.

The minimum-version gate stayed at `0.4.0` deliberately: raising it strands users on
old builds who cannot download the new one, and is not part of a routine bump.

**The guard.** `tools/check_version.py` fails when any of the five disagree, or when
`--tag vX.Y` does not match the app's major.minor. It runs in **both**
`openapi-client.yml` and `flutter.yml`, because a change to `pubspec.yaml` alone
matches only the second — which is exactly the change that caused the drift.

**It was mutation-tested first.** `tools/test_check_version.py` induces six drifts in a
scratch tree (pubspec alone, the display constant, one API fallback, a regressed build
number, a disagreeing tag, a malformed tag) and confirms each is caught, plus three
legitimate cases that must still pass: **6 caught, 3 passed.** A checker that has only
ever seen a clean tree is the defect D-58 records.

**Verified:** `tsc` clean, `eslint` clean, **255 tests still passing**, the three Dart
checkers OK, `check_version.py` OK with `--tag v0.8`.

**What is deliberately still not done.** The `v0.5` tag was **not** added
retroactively (D-65): a tag added months later claims the build was released then, and
it was not. And there is still **no release** — `0.8.0` is the version of a build
nobody has installed, which every document now says rather than implying the number's
correctness means it shipped.

## Phase 8 — post-close: the fix that the fix broke

Bumping the version to `0.8.0` made three update-banner tests fail in CI on `62ba41f`.
The banner they assert on did not render, correctly: their fixtures said the latest
release was `0.6.0` and that "a current build" was `0.5.0`. The app was now `0.8.0`, so
there was no update to offer and nothing to draw. **The test was right and the fixture
was stale** — the same shape of defect as A-31, one layer down: a version number copied
into a place nobody bumps.

The fix (`342c510`) makes the client half of the fixture read `goyeVersion`/`goyeBuild`,
the constants the binary actually reports, and moves the versions that must be *ahead*
of the app to `0.9.0`. So a future bump cannot leave a fixture describing a build the
app no longer is, and the "a current build shows nothing at all" case still fails loudly
if the constant and `pubspec.yaml` ever part company.

**Not run here.** There is no Dart SDK in this sandbox, so neither the failure nor the
fix could be reproduced locally. CI found the defect and CI is the only evidence the
fix works — which is why the run list below is the record, not a local claim.

**All nine workflows green on `342c510`:** API, Android debug, Android emulator smoke,
Android low-end (2 GB), Docker, Flutter, Infra, OpenAPI + Dart client, Windows.

**The other failure on `62ba41f` was infrastructure, not code.** `Android — debug build`
ran twice; one passed. The failing run's annotation is
`Downloading android-ndk-r28c… Error reading Zip content from a SeekableByteChannel` —
a corrupt NDK download in `sdkmanager`, upstream of any project file. It succeeded
unmodified on the next SHA. Recorded rather than retried away: a red run and a green run
on the same commit is a fact about the runner, and saying "flake" without the annotation
would be a guess.

**Decided, not left open (D-68).** The `v0.8` tag points at `3ba62ae`, which predates
both the A-31 correction and this fix, and it is **not being moved** and **not being
followed by a `v0.8.1`**. A published tag is a claim about one commit that others may
have fetched; repointing it silently rewrites what they hold. And a release tag names a
build that was released — none was, so `v0.8.1` would invent a release to tidy a
picture. `v0.8` means "the Phase 8 milestone, reached at `3ba62ae`", which is true, and
nothing more.

**All seven workflows green on `33cad6c`** (the commit recording the above).

## Post-close: `TOKEN_PEPPER` was the hole under the corrected procedure

Correcting `COMPLIANCE.md` §7.3 (D-66) exposed that the document's advice **could not
have worked as written.** `TOKEN_PEPPER` had no boot check: `auth.tokens.ts` falls back
to a literal `'goye-dev-pepper'` when the variable is unset, exactly as `JWT_SECRET`
falls back to its dev value — but only `JWT_SECRET` was refused in production.

So "rotate the pepper to end every session" was, on any deployment that had not set it,
"rotate the pepper to the value published in the repository". And a known pepper turns a
six-digit OTP stored as `HMAC(pepper, code)` into one million guesses: a database dump
becomes working login codes.

**Fixed (`security.ts`)** — missing, dev default, or under 32 characters is fatal in
production, plus the case that is invisible: **`TOKEN_PEPPER` must not equal
`JWT_SECRET`.** If they are the same string an operator following §7.3 believes they
have rotated two keys when they have rotated one.

**One real regression caught before pushing.** `docker-compose.yml` runs
`NODE_ENV=production` and supplied `JWT_SECRET` but not `TOKEN_PEPPER`; without a fix the
Docker smoke test would have started refusing to boot. Compose now supplies both, and
they differ (`compose-only-development-secret…` / `…pepper…`, 50 chars each).

**Verified:** 17 unit tests in `security-config.spec.ts` (all four rejection modes plus
"a laptop still boots"); **261/261** jest (was 255); `tsc` and `eslint` clean. And run
against the real boot path rather than only as a pure function — compose's values
**BOOT**, each of the four defects **REFUSED** with
`Refusing to start: production configuration is unsafe`.

**CI green on `5876fa9`, all seven.** The one that matters most here is
`Docker — compose smoke test`: it boots the real image with the real compose environment,
so the container starting at all is the evidence that the compose fix is right — not my
reading of the YAML. If the pepper had been left out, that job is where it would have
gone red.

**What it would not have caught.** `infra/terraform/main.tf` already generates a random
48-character pepper into SSM, so the AWS path was never exposed. This guards hand-built
deployments and compose — which is what a pilot site does.

**`COMPLIANCE.md` §7.3** now says rotate **both**, names which one ends a session, and
adds the pepper pre-check as its own step. Its sign-off table is still blank: **no one
has signed that document**, so it remains the section a signatory should read first.

## Post-close: the `dynamic` defect list was wrong by seven

The status documents said *"8 OpenAPI operations still return `dynamic`"*. I counted them
instead of trusting the number. **Seven have no JSON body to type** — six are 204s or
`Promise<void>`, and `/metrics` is `text/plain` — so `dynamic` was truthful there. One was
real: `POST /privacy/{entity}/{id}/consent` returns `{ok, action, textVersion}`, its
`@ApiCreatedResponse` carried only a description, and the generated Dart said
`ApiResponse<dynamic>` for a shape the controller already declared.

**Fixed:** `ConsentResultModel` in `api-models.ts`, `type:` on the response, spec and Dart
client regenerated together (D-70). No behaviour changed — `privacy_repository.dart`
discards the body — which is why it went unnoticed; nothing ever reached a screen.

**Side effect worth noting:** the export endpoints looked like candidates for the same
fix, and are not. They stream files, and the app downloads them through its own repository
method rather than the generated operation.

**Verified:** `tsc` clean, `eslint` clean, **261/261** jest, `npm run openapi` → 72 paths /
84 operations / **98 schemas**, `gen_dart_client.py` → **98 models**, all three Dart
checkers OK, i18n 487 × 6. Counts in `FINAL_REPORT.md`, `PHASE_8_VERIFICATION.md`,
`phase-8-demo.md` and this file updated from 97 to 98.

**CI green on `df92a00`, all seven** — including `OpenAPI + Dart client`, which is the job
that would have failed had the spec and the generated client been regenerated out of step.

## Post-close: the audit found Phase 3 had never closed properly

The completion audit turned up four documentation defects. Two were fixed, and the third
was fixed by building the tool that would have caught it.

**The Phase status table was two phases out of date.** It still read "7 ⬜ Not started /
8 ⬜ Not started" at line 69; it had not been touched since the initial commit, so every
reader saw a project that had stopped after Phase 6. 8.7's own caveats are now in that
row rather than left for the exit gate further down.

**The 8.3 gate row made a claim D-70 disproved** — "8 operations that returned `dynamic`
were typed". Corrected in place to say what the nine new routes did and what the audit
later found.

**Phase 3 has a tag, finally.** `phase-3-complete` → **`b4b2179`**, the commit the
Phase 3 exit gate cites. It follows the existing `phase-0/1/2-complete` naming rather
than inventing a `v`-number: `v0.3` is Phase 4's, and renumbering a published list to
repair one gap would break every other reference to it. The hash is recorded here
because that is what `MASTER_SPEC.md` asks of a phase close, and a tag alone is not a
record.

**`docs/phase-3-demo.md` did not exist.** Not deleted — never created (`git log --all`
finds no commit touching it). Phase 3 shipped, was never tagged, and had no demo document,
which is three of the phase-closing rules in `MASTER_SPEC.md` broken for the one phase
that already had no tag. It is now written from the code: every route is a constant in
`app_router.dart` and every widget key is a `static const Key` on the screen that owns it.

**`tools/check_demo_docs.py` + `tools/test_check_demo_docs.py`, both wired into
`flutter.yml`** (D-71). The checker flags invented routes, invented widget keys and
non-existent files in any `docs/phase-*-demo.md`. Its mutation tests caught two real bugs
in it — a key fished out of the middle of a path, and a crash on a document outside the
repo — which is why they were written.

**Verified:** all eight demo documents pass; **3 mutations caught, 3 legitimate passes**;
`check_version` OK, i18n OK, dart client OK, dart symbols OK.

**CI green on `c33386b`, all seven.** `Flutter — analyze and test` is the job that now
runs the demo-doc checker, so a green run there means all eight documents passed the
router comparison in a fresh container rather than only in this sandbox.

**Still open, and not fixable here:** Phase 3 has no `v`-tag (unlike `v0.5`, never
recorded as a decision — simply missing), `v0.8` certifies nothing after `3ba62ae`
(D-68), iOS is unverified, PDF export absent (A-29), no deployment.

## Post-close: the compliance document was describing a screen that does not exist

The audit left one open question — whether `COMPLIANCE.md` still tells the truth now that
Phases 6 and 7 have closed. It did not. Checking each row against the code found **three
documents naming a Settings screen the app has never had**, and two promises whose phase
has expired.

| Where | Claim | Truth |
|---|---|---|
| `COMPLIANCE.md` §5.1 | in-app Settings → Privacy | no Settings screen; `PrivacySheet` opens from a record and shows controls, not the policy |
| `PRIVACY_POLICY.md` header | the app shows this page | nothing renders it |
| `HELPDESK.md` | version from Settings → About | it is on the Help screen |

**§3.4 promised a retention job "in Phase 6".** Phase 6 closed without it. *Superseded in Slice 6:* the automatic jobs now run from `apps/api/src/jobs/` (BullMQ on Redis). The 24-month audit purge stays manual by decision (`docs/OWNER_ACTIONS.md` §9b). **§6.6 promised data-protection training in
Phase 7.** Phase 7 closed without it. Both now say gap, not deferral — the distinction
matters because a deferral has an owner and a date.

**New checker, `tools/check_doc_screens.py`** (D-72). Its first two drafts produced 104
and 34 findings with almost no true positives — `->` means data flow and the convert
stage ladder far more often than it means "tap here". They were thrown away. The shipped
version checks one pattern precisely and is mutation-tested against the three original
sentences: **3 caught, 6 legitimate passes**.

**Verified:** 41 documents scanned, zero findings; `check_demo_docs` still green on all
eight demo docs (3 mutations caught); `check_version` OK; i18n OK; dart client and symbols
OK.

**CI green on `688904c`, all seven.** `Flutter — analyze and test` runs both doc checkers,
so this green is a fresh container agreeing that no document names a screen the app does
not have — not this sandbox agreeing with itself.

## Post-close: the compliance checklist, row by row against the code

The previous turn found three documents naming a Settings screen that does not exist.
This pass went the other way — **re-reading every ✅ in `COMPLIANCE.md` against the file it
cites**, because a checklist that has only ever been written is not a checklist.

**Five rows were wrong, in both directions.**

| Row | Said | Truth |
|---|---|---|
| §4.3 | "TLS terminated at the proxy (Phase 6)" ⚠️ | Phase 6 **delivered it** — `ELBSecurityPolicy-TLS13-1-2-2021-06` on `aws_lb_listener.https`, with an ACM cert |
| §4.4 | "Postgres volume encryption (deployment)" ⚠️ | Phase 6 **delivered it** — `storage_encrypted = true`, gp3; SSM entries are `SecureString` under KMS |
| §2.4 | "one tap" | two taps and a confirmation — and the confirmation is the point |
| §3.4 | retention cron "in Phase 6" | *Superseded in Slice 6:* scheduled (device-token purge daily, escalation hourly, dashboard refresh daily, push every minute). The audit purge is manual by decision |
| §6.6 | training "Phase 7" | Phase 7 closed; there is no data-protection module in the pack |

The first two matter as much as the gaps: **marking delivered work as deferred** is also
untrue, and it hides a credential gap behind a phase number. The honest sentence is
"configured, never `apply`-ed", which is what both rows now say.

**One new finding, recorded rather than fixed.** `converts.service.ts` lists by scope,
stage and search with **no `status` filter**, so a record erased to `status = 'removed'`
is still listed and can still be opened — showing the marker instead of a name. Every
stat filters `status = 'active'` (`stats.service.ts`, `004_stats.sql`), so the dashboards
stay right. It is a **containment gap, not a disclosure one**: no name, phone or address
is shown. It is written into §2 with that distinction stated, because a worker who removes
a record and then sees it in the list will reasonably conclude the removal failed.
Fixing it changes what every screen and test sees — Phase 3 behaviour, not a compliance
edit made during an audit.

**Claims re-verified rather than trusted:** erasure clears nine columns and the e2e test
reads the row back with real SQL (holds); the usage report exposes no phone number
(`phase4.e2e-spec.ts`, holds); the four throttles exist on request/verify/login/refresh
(holds); `CONSENT_TEXT_VERSION` is `2026-12-v1` in the code, matching the policy document.

**Docs:** 41 scanned, zero findings; demo docs still green.

**CI green on `961d18c`, all seven.**

## Post-close: the erased record that stayed in the list

The compliance audit recorded — and I said I would not fix during an audit — that
`GET /converts` had **no `status` filter**, so a record erased to `status = 'removed'`
still appeared in the list and could be opened. On reflection the "don't change behaviour
during an audit" reasoning was wrong for this one. It is a privacy control, a worker
reaches it from the very list that then misreports it, and the fix is narrow enough to
prove in one place (D-73).

**The rule:** visible = `active` + `inactive`; `removed` only when asked for.

`inactive` stays visible deliberately — that is what withdrawn consent looks like, and a
pastor who cannot see a withdrawal cannot honour it. Hiding it would trade a small
compliance failure for a worse one. `removed` is a marker row kept for counts and audit;
`?status=removed` is how an auditor finds it, and nothing is deleted.

**Both queries share one expression.** The page and the count pass the same array, because
a total that contradicts the rows under it is the defect already fixed twice in the
dashboard roll-ups (D-33, D-42).

**A test caught the change.** `services.spec.ts` asserted `LIMIT $4` / `params[3]`; the
new array shifted them. The fixture was updated *and* three assertions added where there
were none — the default omits `removed`, the count's filter equals the page's, and
`?status=removed` still works. The old test proved only that the clamp worked, which is
why nothing noticed the list showed erased people.

**The e2e gap was the real one.** `phase4.e2e-spec.ts` proved the dashboard count fell by
one after an erasure and never asked whether the record left the *list*. It does now, in
both directions.

**Verified here:** 264/264 jest (was 261), `tsc` clean, `eslint` clean, OpenAPI 72/84/98,
Dart client 98 models, i18n and dart-symbol checks OK. **The hierarchy suite could not run
here** — no `ltree` (the standing sandbox limit). It needed CI, and CI supplied it: on
`d44ab58` the `API — lint, test, build` job's **"Hierarchy + routes on real Postgres"**
step is **success** (run 48473997758), so the new assertion — absent from the default
list, present under `?status=removed` — executed against a real `postgres:16` service
container, not a mock.

**All seven workflows green on `d44ab58`.**


### Close-out CI record — `4deb6ac`, eight green

The Phase 8 close-out work is verified on **`4deb6ac`**:

| Workflow | Result |
|---|---|
| API — lint, test, build | ✅ |
| OpenAPI + Dart client | ✅ |
| Flutter — analyze and test | ✅ |
| **iOS — build, sign and upload** | ✅ **first green ever** — `Analyze`, `Unit and widget tests`, `Build without signing` all pass |
| Android — debug build | ✅ |
| Android — emulator smoke run | ✅ |
| Android — low-end usability (2 GB) | ✅ |
| Windows — release build | ✅ |
| Docker — compose smoke test (PR) | ✅ |
| Infra — validate, plan, restore drill (PR) | ✅ |

`sign-and-upload` is **skipped**, correctly: `IOS_SIGNING_READY` is unset because
there is no Apple account. See `docs/OWNER_ACTIONS.md` item 3.

### What the iOS job found, and why it matters

The iOS workflow had never run — its job carried `if: false`. Making it run exposed
**three separate defects**, none of which any amount of reading had found:

1. A `pod install` step in a directory with no `Podfile`, which could never succeed
   (there is no iOS plugin in this app).
2. `flutter build ios --release --simulator`, an unsupported combination.
3. **`Runner.xcodeproj/project.pbxproj` was an unrendered Flutter template** — 12
   Mustache blocks still in it. `Runner.xcscheme` had 2, and `RunnerTests.swift` a
   dangling closing tag that is a Swift syntax error. `xcodebuild` had been calling
   the project "damaged" for eight phases, and there was no build to say so.

The pattern is the point: **a gated workflow does not protect code, it hides it.**
`if: false` reads as "not needed yet" and is really "not YET known to be broken".
`tools/check_ios_project.py` now makes the third defect a fast, local failure.

Getting there took a fourth fix — publishing the step's own output as an annotation —
because the macOS job log is unreachable from the build environment (`gh api` returns
EOF from the results storage), so three runs in a row reported only `exit 1`.

## Leader edit and reassign (migration 024)

Each level's admin may edit and reassign converts in their own unit or below. Before this, only the owning unit could update a convert (`converts_update = app_owns_unit`), so the leader's rule was not implemented.

What is in this slice:
- **RLS (migration 024):** `converts_update` now uses `app_can_edit_convert` (own unit, or any unit below it for a leader role). Soul winners and follow-up workers keep their own unit only.
- **Reassign scope:** a trigger refuses a parish outside the leader's subtree (42501 → 403) and any reassignment by a soul winner or follow-up worker.
- **Audit:** `convert_audit`, append-only (the app role has SELECT and INSERT only). One row per edit or reassignment with actor, action, before and after values of the changed fields.
- **API:** an out-of-scope edit now returns 403 "That decision is outside your scope, so you cannot edit it." (was 404).
- **Tests:** `test/hierarchy/leader-edit.e2e-spec.ts` (19 tests, real Postgres, app role). Three older expectations that asserted "units above are read-only" were rewritten, and one unit test updated for 403.

Not in this slice (left open, not claimed): the Flutter Edit and Reassign controls on the detail screen; offline edits through the sync queue; notifying a new worker and flagging the old worker's open tasks on reassignment (pending reminders already move, migration 023); member edits by leaders.

## Leader edit and reassign, Flutter (Slice 3) — not DONE

Status: **not claimed as DONE.** The code is built and CI is green on commit `dd76eda`. Two things keep it from DONE: the translations are drafts awaiting native review, and the exact Slice 3 wording has not been re-checked against the original request. Push notifications are not live (no token source yet).

CI on `dd76eda` (branch `arena/152eb11a-go-ye`, all `success`): Flutter analyze and test `53156672473`; Android debug `53156672479`; Android emulator smoke and low-end (2 GB) `53156664542`, `53156664389`; iOS build, sign and upload `53156672566`; Windows release `53156672503`; API `53156672467`; OpenAPI + Dart client `53156672458`; Docker `53156672569`; Infra `53156672555`.

| Item | Status | Evidence |
|---|---|---|
| 1. Edit and Reassign on convert detail, role-gated (Android, iPhone, Windows layouts) | Built; CI green | `convert_detail_screen.dart`, `convert_edit_sheet.dart`, `convert_reassign_sheet.dart`, `convert_permissions.dart`. The same screen serves all three platforms; layouts were not checked on a device. |
| 2. Member edit for permitted leaders, within subtree | Built; CI green | `member_form_sheet.dart`, `members_screen.dart` (Edit in row menu, `canEditMembers`). Subtree enforced by the API and RLS. |
| 3. Offline edits and reassignments through the sync queue; clear message on server refusal | Built; CI green | `submitConvertChange`, `submitWrite`, `onRejected` in `sync_queue.dart`. A refusal is recorded and shown on the decision by `RejectedWritesBanner`. |
| 4. Confirmation before reassigning; success message | Built; CI green | Confirm dialog in `convert_reassign_sheet.dart`; `reassignedDone` and `savedOnPhone` messages. No widget test drives the dialog. |
| 5. Six languages; `docs/TRANSLATION_REVIEW.md` | Catalogue done; translations are drafts | 36 new keys in `language.dart`. `tools/check_i18n.py` → OK (542 keys × 6). Every new key is listed as pending native review. |
| 6. Notifications inbox, unread badge, device registration | Built; push not live | `features/notifications/`; dashboard bell with `Badge.count`; route `/notifications`; `POST /notifications/devices` wired but no token source exists, so nothing is registered. |
| 7. Widget tests: role visibility, offline edit, refused change shown | Run in CI; pass | `test/convert_leader_edit_test.dart`. The refused-change test seeds a persisted 403 on the decision; it does not drive the reassign sheet end to end. |
| Static checks | Run locally; pass | `check_i18n.py`, `check_dart_symbols.py`, `check_dart_client.py` OK. All 97 Dart files parse with a tree-sitter Dart grammar (syntax only). |

CI fixes made on the way (each was a real failure, not a skipped check): two analyzer findings (`SessionState` import, `unnecessary_underscores`); the offline test's stage control was off screen, so the notices moved to the top of the decision and the test uses a taller window.

Known gaps, stated plainly:
- No push token source is wired. Push stays off until Firebase credentials and a token source exist (OWNER_ACTIONS §5).
- Signing out does not yet remove the device token; nothing is registered yet.
- The unread badge is on the dashboard bell only, not on the "More" item.
- Layouts on real Android, iPhone and Windows devices have not been checked by hand.
- Branch plan: PR #1 (`arena/152eb11a-go-ye` into `main`, the whole project through Phase 8) is open and mergeable. It has not been merged.

## Slice 4 — device token, reassign tests, unread badges, owner actions — not DONE

Code commit: `82af601` (branch `arena/152eb11a-go-ye`). CI on `82af601`:
Flutter analyze and test `53190348082` success (it runs the new widget tests);
Android debug `53190348052`; Android emulator smoke `53190348045`; Android low-end
(2 GB) `53190348063`; Windows release `53190348049`; iOS compile (no signing)
`53190348083` success (push run; the pull-request run of the same commit was
cancelled, not failed); API `53190352040`; OpenAPI + Dart client `53190352073`;
Docker `53190352171`; Infra `53190352078`.

| Item | Status | Evidence |
|---|---|---|
| 1. Sign-out and user switch remove this phone's token from the server and the device | **Complete (closed in Slice 5).** Sign-out removes the token. A different person signing in now takes the token over on the server (Slice 5, migration 027), so the previous person's row is no longer left behind. | `data/device_token.dart` (`removeDeviceToken`), `data/session.dart` (`signOut` returns false and stays signed in until the server removal succeeds), `common/sign_out.dart`. Tests: `test/device_token_test.dart`. Server: Slice 5 below. Owner note: OWNER_ACTIONS §5. |
| 2. Reassign sheet driven end to end (Area leader): pick, confirm, success; and the 403 case | Complete | `test/convert_reassign_flow_test.dart`: success test checks the confirmation appears before any request, the PATCH body carries the parish and worker, and the success message shows; 403 test checks the refusal is shown and no success is. Run in CI (Flutter analyze and test success). |
| 3. Unread badge on More and on the notifications entry | Complete | `features/shell/app_shell.dart` (`_badged`; More item; More sheet row; sidebar row). `test/notification_badge_test.dart`: count on the bottom bar, on the More sheet entry, none at zero, on the wide sidebar. Run in CI. |
| 4. Owner actions: real-device checks (Android, iPhone, Windows), native review, Firebase credentials | Complete as documentation; none of the checks has been run | `docs/OWNER_ACTIONS.md` §5 (Firebase status, Windows caveat, expired-session gap), §7 (device checks, step lists for edit, reassign and inbox), §8 (native review); closing table rows 7 and 8. `docs/TRANSLATION_REVIEW.md` gained `signOutBlocked`. |

Why DONE was not written for Slice 4: item 1 was partly complete at that point. Slice 5 closes it (below).

Not claimed: no real device was used; no Firebase credentials or push token exist, so nothing has been pushed to a phone; the translations are drafts.

Process note: the sandbox restore left the local branch on the base commit with partial files. The branch was reset to the remote head (`8aa0f09`) and this slice's files were committed on top. Nothing from the remote was overwritten.

## Slice 5 — push token takeover (closes Slice 4 item 1) — DONE

Code commits: `f9fea68` (feature), `ed34fe6f` (Flutter fix: the offline sign-in test timed out through a FutureProvider error path; registration is now the plain function `registerDeviceToken`, and an unused import is removed). CI on `ed34fe6f` (branch head), all green: pull request runs API `53320017071`, Android debug `53320017086`, Docker `53320017144`, Flutter analyze and test `53320017103`, Infra `53320017181`, OpenAPI + Dart client `53320017098`, Windows `53320017195`, iOS build, sign and upload `53320017296`; push runs Android debug `53320012447`, emulator smoke `53320012455`, low-end `53320012482`, Flutter `53320012462`, Windows `53320012513`, iOS `53320012446` (first attempt cancelled by the macOS runner queue, not a code failure; re-run of the failed job succeeded). On `f9fea68` the API push run `53317965477` and OpenAPI push run `53317965443` were also green.

DONE: every item below is complete and CI is green on the branch head. Two limits are stated, not hidden: at the time, the purge and dead-token removal ran only when an Admin called `POST /notifications/dispatch`. *Superseded in Slice 6:* the purge is now scheduled daily, and dispatch runs every minute. The Flutter tests ran in CI only.

| Item | Status | Evidence |
|---|---|---|
| 1. Token takeover: `POST /notifications/devices` moves another user's token to the caller (`user_id`, `updated_at`), no 409 | Complete | Migration `027_device_token_takeover.sql`: `device_token_register` (SECURITY DEFINER, acts only for `app_user_id()`, RLS unchanged). `integrations/notifications.controller.ts` returns `outcome` (`created`, `refreshed`, `taken_over`). Real DB: `test/hierarchy/device-tokens.e2e-spec.ts` ("a different user registering the token takes it over"). |
| 2. Audit entry on every takeover (old user, new user, time; no token value) | Complete | Same function writes `audit_logs` `device_token.takeover` (`details.from_user_id`, `to_user_id`, `at`). Test: "writes one audit row per takeover ... no token value" (a refresh by the same holder writes none). |
| 3. Stale tokens: FCM unregistered or invalid deletes the row | Complete | `message-channel.ts` (`DeliveryResult.tokenInvalid`); `channels/whatsapp-push-email.channel.ts` (`fcmTokenIsDead`: UNREGISTERED, or 400 about the registration token; a payload or outage error is not dead). `notifications.service.ts` deletes it during dispatch. Tests: `src/unit/integrations.spec.ts` ("marks only a dead token"), `device-tokens.e2e-spec.ts` ("deletes a token FCM reports dead, and keeps a live one"). |
| 4. Purge tokens not refreshed in 60 days, under `retention_policy` | Complete | `retention_policy` row `device_tokens` (60 days, only inactive); `device_tokens_purge_stale()` reads it and uses `app_now()`. Dispatch runs it on every call. Tests on the simulated clock: "removes only tokens not refreshed in 60 days" (60 days kept, 61 removed); "window is the retention_policy row"; "dispatch runs the purge and reports it". **Not scheduled** (*superseded in Slice 6: now scheduled daily and at each dispatch*): it ran only when an Admin called `POST /notifications/dispatch` (OWNER_ACTIONS §5). |
| 5. App: remove the 409 workaround; sign-in registers and takes over; Flutter tests | Complete. CI: Flutter analyze and test `53320017103` and push `53320012462` success | `data/device_token.dart`: `forgetOtherUsersToken` removed. `data/session.dart`: its call removed. `features/notifications/device_registration.dart`: comments updated. `test/device_token_test.dart`: the workaround tests replaced by tests of `registerDeviceToken` (a different person signing in: the record moves to them; offline keeps the old record; same person refreshes). Run by CI. |
| 6. Real-DB tests: takeover; no read, list or delete of another's token; audit; purge removes only old rows; regular registration | Complete (local) | `test/hierarchy/device-tokens.e2e-spec.ts` (12 tests), `test/hierarchy/phase4.e2e-spec.ts` (the old 403 expectation changed to the takeover contract). Local run: full API suite 33 of 33 suites, 538 of 538 tests, coverage thresholds met (`npm run test:cov`, CI command). |
| 7. Docs and generated code: OWNER_ACTIONS §5, PERMISSION_MATRIX, COMPLIANCE (token retention 3.6), PROGRESS; OpenAPI and Dart client regenerated | Complete | `apps/api/openapi.json` and `packages/shared/lib/src/{models,operations}.dart` regenerated with `npm run openapi` and `tools/gen_dart_client.py`. CI's drift check runs on the pushed commit. |

Corrections recorded here:
- The old comment in `notifications.controller.ts` said another user's token returns 409. The real answer was 403 `outside_scope` (RLS, SQLSTATE 42501, mapped in `common/errors.ts`). Both are gone now: the takeover returns 201.
- `device_tokens` had no `updated_at` column; migration 027 adds it.

Assumption to confirm on production (OWNER_ACTIONS §6): the migration owner bypasses row-level security, as `DATABASE_ADMIN_URL` already requires. The takeover and purge functions depend on it.

Not run locally: the KPI probe (`test/kpi-probe/run.py`) needs `psql`, which the sandbox does not have; CI ran it in the API job on `ed34fe6f`. No Flutter SDK, so `flutter analyze` and `flutter test` ran in CI only. No real device was used.

## Slice 6 — scheduling (the final small slice)

Goal: nothing that should happen automatically depends on an Admin calling an endpoint by hand. The four automatic jobs run from the API itself (BullMQ on Redis, `apps/api/src/jobs/`). Purges that `docs/COMPLIANCE.md` §7.1 and §10 require a person to confirm stay manual, and are listed with who confirms and how often in `docs/OWNER_ACTIONS.md` §9b.

Decision record: `docs/DECISIONS.md` D-81 (and D-8, §3.4 updated).

| Item | Status | Evidence |
|---|---|---|
| 1. Push dispatch every minute as a background job, with a lock so two instances never send twice; Admin `POST /notifications/dispatch` kept | Complete | `jobs/job-schedule.ts` (`push_dispatch`, `* * * * *`, Africa/Lagos). The lock is a committed claim in the database: `notifications.push_status = 'sending'` (migration `028_scheduled_jobs.sql`), taken with `FOR UPDATE SKIP LOCKED`, released on a throw, and reclaimed only after 10 minutes. The admin route still calls the same `dispatchPending()`. Tests in `test/hierarchy/scheduled-jobs.e2e-spec.ts`: "sends a pending push from the queue, with no Admin request"; "two API instances on one queue never send the same row twice"; "concurrent dispatch runs in one process do not double-send"; "a claim left by a crashed run is reclaimed only after the timeout" |
| 2. Daily: stale device-token purge, 24-month audit purge, `unit_stats` refresh; compliance-confirmed purges stay manual and are listed | Complete, with the audit purge manual by decision | Scheduled: `device_token_purge` daily 02:15 and `unit_stats_refresh` daily 02:30. Tests: "daily device-token purge: simulated clock removes only rows past the window, once"; "daily unit-stats refresh covers every unit and is idempotent". Not scheduled: `purge_audit_older_than(730)`, because §7.1 and §10 require confirmation. It is listed in `docs/OWNER_ACTIONS.md` §9b with the confirmer (parish Admin on duty, second person on the log) and frequency (monthly). The test "registers the four schedules" asserts no `audit_purge` schedule exists |
| 3. Follow-up escalation scheduled, not only callable; show the schedule; simulated-clock test | Complete | `followup_escalation`, hourly at :05. `FollowupService.escalateScheduled` runs as the system role and skips any task escalated in the last 24 h. The old comment that a BullMQ job called `escalateOverdue` was false, and has been replaced. Test "escalation on a simulated clock: one step per 24 h, never two in a day": the first run moves to the pastor; 23 hourly runs change nothing; a run 25 h later moves to the area leader; a later run changes nothing. Schedule printed by the "registers the four schedules" test: `* * * * * push_dispatch`, `5 * * * * followup_escalation`, `15 2 * * * device_token_purge`, `30 2 * * * unit_stats_refresh` |
| 4. Every job idempotent; one count-only log line per run; Sentry alert on repeated failure | Complete (alert wiring tested without a live DSN) | Idempotency per job (see `docs/DECISIONS.md` D-81). One line per run: `job=push_dispatch outcome=ok considered=2 sent=0 failed=0 waiting=2 invalid_tokens_removed=0 duration_ms=5` (seen in the live smoke log). `summaryLine` unit test: one line, counts only. Alert: `FailureTracker` counts consecutive final failures in Redis; it alerts at three for minute and hour jobs, two for daily jobs, and a success resets the count. Test "alerts only after the schedule threshold of consecutive failures, and a success resets it". It calls `reportError` (`common/crash-reporting.ts`), which is a no-op without `SENTRY_DSN`. No live Sentry project was tested |
| 5. Tests: job runs without an Admin request; two concurrent runs do not double-send; failed run retries; simulated-clock test for the daily jobs | Complete | Each is a named test in `scheduled-jobs.e2e-spec.ts`: "sends a pending push from the queue, with no Admin request"; "concurrent dispatch runs in one process do not double-send" (four runs at once, 20 rows, 20 sends); "a run that throws is retried by the queue, and the retry sends" (the first attempt throws, BullMQ retries after backoff, the row is sent); "a throw mid-run releases the claimed rows so the next run sends them"; the two daily-job tests above |
| 6. `OWNER_ACTIONS.md`, `COMPLIANCE.md`, `PROGRESS.md` updated; no document still says "nothing is scheduled" | Complete | `docs/OWNER_ACTIONS.md` §9 (schedule, manual purges, production settings) and row 9 of the closing table. `docs/COMPLIANCE.md` §3.4, §3.6, the risk row, §10 "How the purge runs", §7.1 rule, and the corrections note. `PROGRESS.md`: §3.4 note and deviations row marked superseded, Slice 5 limit marked superseded, this section. Also updated: `docs/DECISIONS.md` (D-8, the §3.4 note, D-81), `docs/SYSTEM_BIBLE.md`, `docs/MAINTENANCE.md`, `docs/phase-3-demo.md`, `operations.service.ts` header, and the dispatch and escalate route descriptions. Search after the change: see "Checks run" below |

### Checks run (on the working tree at this commit)

- `npx jest src/unit` (via `npm run test:unit -- --ci`): 9 of 9 suites, 136 of 136 tests.
- Full API suite, as CI runs it: `npx jest --config ./test/jest-coverage.json --runInBand --ci` against real Postgres 16 (role `goye_app`, RLS forced) and real Redis 7.4.2. 35 of 35 suites, 557 of 557 tests, exit 0 with the coverage gate.
- `scheduled-jobs.e2e-spec.ts` alone: 11 of 11.
- `npm run build`: exit 0 (28 migrations copied).
- ESLint with `--max-warnings=0` on `src` and `test`: exit 0. Prettier on the changed files.
- OpenAPI and Dart client regenerated (`npm run openapi`, `tools/gen_dart_client.py`). Only the two changed route descriptions differ.
- Search for "nothing is scheduled", "no cron", "no scheduler", "no job queue", "until a scheduler is added" across `*.md` and `*.ts`: the only hit left is the quoted row in this section, which is the item being checked.
- Live smoke: `node dist/main.js` with `JOBS_ENABLED=true` and real Redis. Log shows `jobs started: push_dispatch, followup_escalation, device_token_purge, unit_stats_refresh`, then `job=push_dispatch outcome=ok ...` on the next minute, with no HTTP request.

### Limits, stated not hidden

- **No push is delivered yet.** The production push channel still needs the Firebase credentials in `docs/OWNER_ACTIONS.md` §5. Until then `push_dispatch` runs every minute and reports `sent=0`, with rows waiting.
- **The device-token purge is automated on a reading of §7.1.** §7.1 covers "the tables that are due", and the device-token purge is a table. §3.6 already documents it as automatic. The data-protection officer should confirm this reading (`OWNER_ACTIONS` §9b, item 4).
- **The manual escalate route is unchanged.** Each call still moves a task one step, so it is not idempotent. Its description now says so. The automatic path is the one with the 24-hour guard.
- **A send that throws uses one message quota unit** (`MessagingService.send` takes the unit before the channel call and does not give it back on an exception). This is a small over-count, not a double send.
- **Job health is not on `/operations`.** That page still reports the sync outbox only.
- **Multi-instance production is tested in-process, not on separate hosts.** The two-instance test runs two workers in one process against one Redis and one database.
- **Not run:** the Flutter suite (no change to Flutter in this slice, and the Flutter job was green on `0458dd2`); the live Sentry alert; the production Redis deployment.

**CI on `91097d7` (this slice's code commit), all green, push event:** API — lint, test, build `53335531255`; OpenAPI + Dart client `53335531163`; Docker — compose smoke test `53335531147`; Flutter — analyze and test `53335531262`; iOS — build, sign and upload `53335531216`. Android, Windows and Infra did not run: their workflows are path-filtered to `apps/mobile_desktop/**` or `infra/**`, which this slice does not touch. The last full matrix on Flutter and Android was `0458dd2`.

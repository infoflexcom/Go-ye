# Go-Ye — Progress

Product: Go-Ye, RCCG Soul-Winning & Follow-Up Portal (Vision 2032 / LightUp Campaign). Builder: Infoflex.
Memory rule: at the start of every phase and after any interruption, re-read `docs/MASTER_SPEC.md` and this file before doing anything.

## Current phase

Phase 2 — System Design & Backend Skeleton: **complete, Exit Gate green, tagged `v0.2`**.
Phase 3 has NOT been started. Do not start it until instructed.

## Phase status

| Phase | Name | Status |
|---|---|---|
| 0 | Foundations / setup (spec, branding, monorepo skeleton) | ✅ Complete |
| 1 | Requirements & Foundations | ✅ Complete (tag `v0.1`) |
| 2 | System Design & Backend | ✅ Complete (tag `v0.2`) |
| 3 | Core Modules (3.0 shell, 3.1 hierarchy mgmt, 3.2 converts, 3.3 members, 3.4 dashboards, 3.5 follow-up, 3.6 tracts) | ⬜ Not started |
| 4 | Integration & Security | ⬜ Not started |
| 5 | Testing & Pilot (gate: pilot satisfactory? NO = back to Phase 3, YES = continue) | ⬜ Not started |
| 6 | Deployment & Rollout | ⬜ Not started |
| 7 | Training & Adoption | ⬜ Not started |
| 8 | Monitoring & Continuous Improvement | ⬜ Not started |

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

## Done

- Phase 2 (2.1–2.7): append-only migration chain (`001_init` … `006_rls_hardening`), RLS policies for the record tables + `users`, hierarchy trigger that rewrites descendant ltree paths on move, unit_stats triggers + `refresh_all_unit_stats()`, OTP/password auth with rotating refresh tokens, the full CRUD + stats + admin API, the generated Dart client, and two suite files (hierarchy, routes) plus unit tests. 34 integration + 71 unit tests green; coverage 84.7%.
- Defects found and fixed while proving the above: `asSystem` ran a read-only transaction but token writes needed write access (split into `asSystemWrite`); a static array on the mock SMS provider leaked across module copies (now an injected singleton behind token `SMS_PROVIDER`); an untyped `$1` reused in `SELECT` + `WHERE` silently made the OTP `exists` check false; nested `asUser` calls opened a second connection and could not see uncommitted rows (now refused, and create/update are single CTEs); a column list reused across aliases via `.replace('u.', 'i.')` produced "missing FROM-clause entry" in users create; promoting a convert twice duplicated the member; `/admin/summary` shipped the raw `pg` QueryResult for `byStage`; `/auth/*`, org-unit and health responses were missing from the OpenAPI document.
- Phase 1 (1.1–1.7): all deliverables above committed on `arena/152eb11a-go-ye`; CI green for API, Flutter, Android, Android-emulator, Windows, Docker; iOS workflow intentionally stubbed (no macOS runner) and documented.
- Phase 0: read `proposal.pdf` (10 pages, full text + tables extracted), viewed `soulwinning.png` flowchart, viewed `logo.jpg` (APP logo) and `logo-source.png` (Infoflex logo); saved `docs/MASTER_SPEC.md`; copied uploads into `assets/branding/` and `docs/`; created monorepo skeleton; initial commit.

## Failing tests

None. `npm run test:unit` 71/71, `npm run test:hierarchy` 34/34 (real Postgres), `npm run test:cov` meets its thresholds. Phase 1 workflows remain green on `arena/152eb11a-go-ye` (iOS intentionally stubbed, not a gate).

## Known issues / carried forward

- **Logo resolution.** `logo.jpg` is 221×228 px, so icons above 192 px are upscaled and look soft. Re-run `tools/gen_flutter_platform.py`-adjacent icon pipeline when a higher-res original arrives (see `assets/branding/generated/README.md`).
- **gradle wrapper.** `android/gradle/wrapper/gradle-wrapper.jar` and `gradlew` are gitignored by the Flutter template: `flutter build` injects them on the runner. CI confirms this works; no action needed.
- **iOS not built.** Needs a macOS runner + Apple signing. `.github/workflows/ios.yml` is a documented stub with the activation steps.
- **Dart client compiled only in CI.** The sandbox cannot reach `pub.dev` or a Dart SDK download host, so `dart analyze` runs in `.github/workflows/openapi-client.yml`; locally the generated code is checked structurally by `tools/check_dart_client.py`. If CI and local ever disagree, CI is the authority. `apps/api/openapi.json` is committed (it is the published contract the client is generated from and CI drift-checks it).
- **Privileged DB role.** Migrations and the seed run as `DATABASE_ADMIN_URL` (owner) because `goye_app` is `NOSUPERUSER NOBYPASSRLS` and has no `CREATE` on `public`. The API itself always connects as `goye_app`, so RLS is genuinely in force.
- **Nest Swagger needs compiled metadata.** `npm run openapi` boots the built app; the tsx/ts-jest transpile path does not emit the decorator metadata DTOs need, so generating from source fails with "circular dependency detected". Always generate from `dist`.
- **Unused route surface.** `followup_tasks` / `followup_logs` / `tracts` / `tract_shares` have tables and RLS but no endpoints yet — they arrive in Phase 3.
- **Mock SMS only.** Codes are printed to the API log; Twilio/Termii land in Phase 4 behind the same `SmsProvider` interface.
- Sandbox cannot reach pub.dev / storage.googleapis.com, so Flutter runs only in CI; local Windows/Android runs were verified through GitHub Actions.

## Next step

Phase 2 is complete and tagged `v0.2`. Await instruction to start **Phase 3 — Core Modules** (3.0 shell, 3.1 hierarchy management, 3.2 converts, 3.3 members, 3.4 dashboards, 3.5 follow-up, 3.6 tracts). Re-read `docs/MASTER_SPEC.md`, this file, and `docs/phase-2-demo.md` first.

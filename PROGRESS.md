# Go-Ye — Progress

Product: Go-Ye, RCCG Soul-Winning & Follow-Up Portal (Vision 2032 / LightUp Campaign). Builder: Infoflex.
Memory rule: at the start of every phase and after any interruption, re-read `docs/MASTER_SPEC.md` and this file before doing anything.

## Current phase

Phase 1 — Requirements & Foundations: **complete, Exit Gate green, tagged `v0.1`**.
Phase 2 has NOT been started. Do not start it until instructed.

## Phase status

| Phase | Name | Status |
|---|---|---|
| 0 | Foundations / setup (spec, branding, monorepo skeleton) | ✅ Complete |
| 1 | Requirements & Foundations | ✅ Complete (tag `v0.1`) |
| 2 | System Design & Backend | ⬜ Not started |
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

## Done

- Phase 1 (1.1–1.7): all deliverables above committed on `arena/152eb11a-go-ye`; CI green for API, Flutter, Android, Android-emulator, Windows, Docker; iOS workflow intentionally stubbed (no macOS runner) and documented.
- Phase 0: read `proposal.pdf` (10 pages, full text + tables extracted), viewed `soulwinning.png` flowchart, viewed `logo.jpg` (APP logo) and `logo-source.png` (Infoflex logo); saved `docs/MASTER_SPEC.md`; copied uploads into `assets/branding/` and `docs/`; created monorepo skeleton; initial commit.

## Failing tests

None. All workflows green on `arena/152eb11a-go-ye` (iOS intentionally stubbed, not a Phase 1 gate).

## Known issues / carried forward

- **Logo resolution.** `logo.jpg` is 221×228 px, so icons above 192 px are upscaled and look soft. Re-run `tools/gen_flutter_platform.py`-adjacent icon pipeline when a higher-res original arrives (see `assets/branding/generated/README.md`).
- **gradle wrapper.** `android/gradle/wrapper/gradle-wrapper.jar` and `gradlew` are gitignored by the Flutter template: `flutter build` injects them on the runner. CI confirms this works; no action needed.
- **iOS not built.** Needs a macOS runner + Apple signing. `.github/workflows/ios.yml` is a documented stub with the activation steps.
- **Auth, DB schema, modules** are Phase 2/3; Phase 1 API intentionally exposes only `/health`.
- Sandbox cannot reach pub.dev / storage.googleapis.com, so Flutter runs only in CI; local Windows/Android runs were verified through GitHub Actions.

## Next step

Await instruction to start **Phase 2 — System Design & Backend**. Re-read `docs/MASTER_SPEC.md`, this file, and `docs/phase-1-demo.md` first.

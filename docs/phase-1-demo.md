# Phase 1 — Requirements & Foundations: Demo Notes

Branch: `arena/152eb11a-go-ye` · Tag: `v0.1` · Date: 2026-12-07
Product: Go-Ye — RCCG Soul-Winning & Follow-Up Portal (Vision 2032 / LightUp). Built by Infoflex.

## What this phase proves

Nothing spiritual has been built yet — and that is the point. Phase 1 proves that the
*ground* is solid: the written requirements match the Master Spec, the brand is processed,
the three-client repository exists and compiles, and every claim below is backed by a
green CI run rather than by a developer saying "works on my machine".

## 1. Documents (1.1 – 1.3)

| File | What it contains |
|---|---|
| `docs/REQUIREMENTS.md` | User stories for Admin, Country/Region/Province/Zone/Area/Parish leaders, soul-winner, follow-up worker and convert. Covers convert registration at every level, the member register, dashboards, and the Admin country drill-down. |
| `docs/PERMISSION_MATRIX.md` | Role × action matrix (add convert, view converts, edit, add member, view members, view dashboards, export) with the exact `path <@ user_unit.path` subtree rule and a note that it is enforced in API **and** Postgres RLS. |
| `docs/ARCHITECTURE.md` | Mermaid system diagram (clients → NestJS → Postgres/Redis/S3/FCM/SMS/Sentry), hierarchy diagram, and the target ERD (`org_units` ltree, users, converts, members, follow_up tasks/logs, stage history, tracts, shares, audit log, unit stats). |
| `docs/ASSUMPTIONS.md` | 8 explicit Phase 1 assumptions (app id, min SDK, x64 Windows, iOS deferral, English-only, public `/health`, convert ≠ user). |
| `docs/DECISIONS.md` | 10 technical decisions with reasons and consequences (generated platform folders, pinned toolchain, RLS-mandatory, iOS stub, launch-based verification…). |

Consistency check: the nine roles, seven org levels, five convert stages, six languages,
consent-first rule and the drill-down requirement appear identically in the spec, the
requirements and the matrix.

## 2. Branding (1.4)

`assets/branding/generated/`:

- `logo-transparent.png` — 1024×1024 master. White background flood-filled from the border
  to alpha 0; the white dove **inside** the emblem is preserved.
- `android/` — `ic_launcher` at 48/72/96/144/192, adaptive foreground 432, Play 512.
- `ios/` — 19 AppIcon files (20→1024, phone + iPad + marketing), flattened onto white
  because the App Store rejects alpha in icons.
- `windows/` — `app_icon.ico`, 7 sizes (16→256).
- The app itself consumes `assets/images/app_logo.png` (512px) and the Infoflex credit
  image `assets/images/infoflex_logo.png` (trimmed + placed on white; the source PNG has a
  beige background and a halo, so it is never composited raw onto a dark surface).

Known limitation, recorded rather than hidden: the source `logo.jpg` is 221×228 px, so
anything above ~192 px is upscaled and soft. When RCCG supplies a vector or high-res
original, the pipeline is re-run unchanged. `logo-source.png` is used **only** for
"Built by Infoflex" — never as an app icon or installer icon.

## 3. Monorepo (1.5)

```
apps/
  api/                 NestJS 10 + TypeScript, Jest + supertest, ESLint + Prettier, Dockerfile
  mobile_desktop/      ONE Flutter project: android/ ios/ windows/
    lib/main.dart      ProviderScope
    lib/app.dart       MaterialApp.router
    lib/router/        go_router (Riverpod provider)
    lib/theme/         navy/green/red/white palette, 48px touch targets, text-scale clamp
    lib/features/splash splash screen + Infoflex footer
    test/              3 widget tests + 1 brand-strings test
packages/shared/       roles, org levels, stages, languages constants (TS)
assets/branding/       source logos + generated icon sets
tools/                 gen_flutter_platform.py (regenerates platform folders)
docs/                  spec, requirements, matrix, architecture, assumptions, decisions
docker-compose.yml     Postgres 16 + Redis 7 + API, healthchecked
.github/workflows/     7 workflows
```

App shell decisions worth seeing in the code: the splash logo is clamped between 96 and
220 px and re-lays out for phone, tablet and desktop; the footer carries the Infoflex
logo at 22 px; text scaling is clamped to 0.9–1.6 so a field worker with large system
fonts does not lose the button.

## 4. CI (1.6) — every gate, with the run that proves it

| Workflow | Job | Run | Result |
|---|---|---|---|
| API — lint, test, build | lint (`--max-warnings=0`), unit, e2e, build, boot `dist/main` and curl `/health` | 47825064353 | ✅ |
| Flutter — analyze and test | `flutter analyze --fatal-infos`, `flutter test` | 47825064332 | ✅ |
| Android — debug build | `flutter build apk --debug`, verify + upload APK | 47825922471 | ✅ |
| Windows — release build | `flutter build windows --release`, verify bundle, **launch exe**, assert window title, screenshot, zip | 47829683363 | ✅ |
| Docker — compose smoke test | `docker compose up --build`, wait `/health`, `pg_isready`, `redis-cli ping` | 47825064261 | ✅ |
| Android — emulator smoke run | boot KVM emulator, install APK, launch, assert focus, screenshot | 47848583324 | ✅ |
| iOS — build (stub) | documents missing macOS runner + signing, `if: false` | n/a | stubbed by design |

Two real bugs were caught and fixed by this CI, which is the argument for having it:

1. **Android failed on the artifact upload, not the build.** `defaults.run.working-directory`
   does not apply to `uses:` steps, so the upload path pointed at the repo root. Fixed to
   `apps/mobile_desktop/build/...` and the APK now uploads.
2. **The e2e test failed to compile.** `import * as request from 'supertest'` is not callable
   under this TS config; changed to a default import.
3. **The emulator job silently failed.** The inline `script:` block aborted with exit 127 before
   any output. Moved the logic into `tools/android_emu_smoke.sh` (shell-checkable locally) and
   made it write a trace file that CI republishes as a check-run annotation, because log
   archives were unreadable from this environment. The APK installed and the window focused;
   the run is green.

## 5. Hello-world (1.7)

**API**

```console
$ curl -s http://localhost:3000/health
{"status":"ok","service":"goye-api","version":"0.1.0","timestamp":"2026-12-07T..."}
```

Verified three ways: unit test on `AppService`, supertest e2e on the Nest app, and a CI
step that boots the compiled `dist/main` and greps the JSON.

**Windows** — `flutter build windows --release` produces
`build/windows/x64/runner/Release/goye.exe` next to `flutter_windows.dll` and `data/`.
CI then double-clicks it for us: `Start-Process`, poll for `MainWindowTitle`, assert it
contains `Go-Ye`, screenshot the screen, kill it. It is uploaded as the
`goye-windows-launch-screenshot` artifact, plus `goye-windows-portable.zip` and the bare exe.

**Android** — same idea on a headless Pixel 5 (API 34, x86_64, KVM): install
`app-debug.apk`, `am start -n com.infoflex.goye/.MainActivity`, confirm the focused window
belongs to `com.infoflex.goye`, screencap (>20 KB, i.e. actually rendered, not a blank frame).

**Local run** (for the reviewer, on a machine with the SDKs):

```bash
# API
cd apps/api && npm ci && npm run start:dev

# Postgres + Redis + API
docker compose up --build && curl localhost:3000/health

# Flutter (any client)
cd apps/mobile_desktop && flutter pub get && flutter run -d windows
```

## 6. Exit Gate — result

| Gate | Status |
|---|---|
| All `/docs` exist and are consistent with the Master Spec | ✅ |
| CI green for API tests, Flutter tests, Android build, Windows build | ✅ |
| Windows hello-world `.exe` launches and shows the logo | ✅ (launch + window assert + screenshot in CI) |
| `docker-compose up` starts Postgres + Redis + API with working `/health` | ✅ |
| `/docs/phase-1-demo.md`, `PROGRESS.md` updated, tag `v0.1` | ✅ |

Carried into Phase 2 (not Phase 1 failures): logo needs a high-res original; iOS needs a
macOS runner; auth, schema, RLS policies and the three core modules are next.

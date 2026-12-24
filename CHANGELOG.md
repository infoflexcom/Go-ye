# Changelog

All notable changes to Go-Ye. Format follows [Keep a Changelog][kac]; the release
rules are in [`docs/RELEASES.md`](docs/RELEASES.md).

[kac]: https://keepachangelog.com/en/1.1.0/

**Read this first.** The numbered sections below are the project's **phases**, not
client releases. A phase tag (`v0.8`) marks a milestone in the build; a release tag
(`vX.Y.Z`) marks a build handed to users, and **no release tag exists yet** — the
pilot has not shipped. `apps/mobile_desktop/pubspec.yaml` reads `0.8.0+8` as of the
Phase 8 close — that number is now correct and guarded in CI by
`tools/check_version.py`, but **no build carrying it has been released**, so it is not
yet a version anyone has installed.

---

## [Unreleased]

### Added
- **Feedback in the app** (Phase 8.3, API): a signed-in user can send a message —
  a defect, a question, praise or a complaint — and an Admin reads it in an inbox
  that puts unhandled messages first and records what was done about each one.
- **Feature-request log** (Phase 8.3, API): users propose ideas, vote on them once
  each, and an idea marked shipped must name the release it went out in, so a user
  can find out when their idea arrives.
- **Operational monitoring** (Phase 8.2): `GET /metrics` in Prometheus text format
  (per-route latency, request and error totals) and `GET /operations`, an Admin
  report grading database health, sync-queue health and SMS/WhatsApp spend against
  each channel's monthly cap.
- **KPI report** (Phase 8.1): `GET /kpis/report` returns the figures the Directorate
  asked for — tracts shared and opened, decisions, % contacted within 24 hours,
  follow-up completion against its 60% target, % baptised and % planted within six
  months, neglected converts, active soul-winners, parishes onboarded, and converts
  and members per country and per region. Exportable as CSV and Excel.

### Fixed
- **The app reported the wrong version.** `pubspec.yaml` said `0.5.0+5` while the code
  was at Phase 8, so every artefact misreported itself — including the version stamped
  into a feedback message. It now reads `0.8.0+8`, the API's fallback release catalogue
  agrees, and `tools/check_version.py` fails the build if any of the four sources that
  state a version drift apart again (A-31).
- Unmatched requests — a typo'd client endpoint, a scanner — were counted by
  nothing, so `/metrics` under-reported traffic. They are now counted under an
  `<unmatched>` route label, without double-counting routed requests (Phase 8.2).

### Known limitations
- No PDF export of the KPI report; CSV and SpreadsheetML only (A-29).
- The API has no version endpoint, so a support conversation cannot begin with
  "which server version are you on" (`docs/RELEASES.md`).
- `/metrics` counters are per instance and reset on restart (A-30).
- Spend and health queries in `operations.service.ts` have not been executed
  against a real database in the build sandbox; they are covered by unit tests and
  a CI probe, not by a live run here.
- The in-app feedback **button** and the Admin **inbox screen** are not built yet —
  this entry covers the API, which was the agreed first slice.

---

## Phase 7 — Training, adoption and the pilot pack (`v0.7`)

### Added
- Nine training guides as PDFs, generated from `tools/gen_training_guides.py`.
- The pilot plan, feedback template and report template.

### Not delivered
- Screenshots and recordings named in the plan were not captured.
- No production deployment; `terraform apply` was never run against a real account.

---

## Phase 6 — Security, privacy and platform (`v0.6`)

### Added
- Phone OTP and email/password sign-in, account lockout, an audit trail of access
  to personal data.
- Six interface languages.
- A Windows client with a signed installer path and an updater that verifies the
  download's hash before running it.
- Crash reporting on both sides, built so it cannot leak a person's data.
- Android release builds; an iOS build that compiles and tests but produces no
  signed artefact.

---

## Phase 5 — Scale and reliability (`v0.4` tag; the `v0.5` milestone was not tagged)

### Added
- Dashboard figures read from a roll-up table rather than counted live, rebuilt when
  older than an hour, with a verify endpoint comparing cache against live counts.
- Offline queue and sync with conflict records.
- A load test recording a 2s p95 at 100 concurrent users on a 2-core sandbox
  (A-25 states exactly what that does and does not prove).

### Note
The `v0.5` milestone was completed and recorded in `PROGRESS.md` but **never
tagged**, so tags run `v0.4` → `v0.6`. Recorded rather than papered over; see
`docs/RELEASES.md`.

---

## Phase 4 — Security hardening (`v0.3`–`v0.4`)

### Added
- Row-Level Security on personal data, consent capture before a convert is stored,
  retention policy, and erasure requests with an audited path.
- Data-removal and export endpoints.

---

## Phase 3 — The hierarchy (`v0.2`)

### Added
- Org units Admin > Country > Region > Province > Zone > Area > Parish, with
  `ltree` paths and visibility as `path <@ user_unit.path`.
- Converts, members, follow-up tasks and promotion to member.

---

## Phase 2 — Authentication and the shell (`v0.1`)

### Added
- The API skeleton, migrations, RLS helper functions, and the sign-in shell for all
  three clients.

---

## Phase 1 — Foundations (`v0.1`)

### Added
- Requirements, architecture, branding, the monorepo, CI, a hello-world API and a
  splash screen.

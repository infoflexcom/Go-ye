# Go-Ye — System Bible

The one document someone reads to understand the whole system, and to find the thing
they need without reading the codebase. Phase 8.5.

Everything here is taken from the repository as it stands. Where something is not
built, or not proven, it says so — this document is the reference people will trust,
so a plausible-sounding claim in it is worse than a gap.

**Contents**

1. What the system is
2. Architecture
3. The hierarchy, and the one rule
4. The data model — all 25 tables
5. Roles and what each can do
6. The API: every module, and what it is for
7. The three clients
8. Background behaviour: caches, sync, notifications
9. Security and privacy, as built
10. Where every credential lives (not the values)
11. Build and release: Android, iPhone, Windows
12. Runbooks — index to the detailed ones
13. Known limitations, in one place

---

## 1. What the system is

A soul-winning and follow-up portal for a church with a strict hierarchy. A believer
records a convert on a phone; that record rolls up through Parish → Area → Zone →
Province → Region → Country → Admin, and the numbers the Directorate sees are those
roll-ups. Three clients — Android, iPhone, Windows — are one product against one API
and one database.

The design constraint that shapes everything: **the people using it are in a Nigerian
parish on a shared, often low-end phone, sometimes with no network.** Offline writes
queue and sync; the interface is in six languages; nothing depends on a desktop.

---

## 2. Architecture

```
  Android / iPhone / Windows  (Flutter, one codebase in apps/mobile_desktop)
            │
            │  HTTPS, JWT bearer, REST
            ▼
  apps/api  (NestJS 10, Node 22, TypeScript)
     │        ├── 19 controllers, 19 modules
     │        ├── RLS on nearly every table: the database filters by caller
     │        └── generated OpenAPI → packages/shared (Dart client, committed)
            │
            ▼
  PostgreSQL (ltree for the hierarchy, RLS policies, triggers maintaining roll-ups)
            │
            ├── Redis (rate limiting)
            └── S3 (tract media); SSM (secrets); ECS + RDS + ALB (infra/terraform)
```

Two things about this picture matter more than the boxes:

- **The Dart client is generated from the API's OpenAPI and committed.** A route whose
  parameters are missing from the spec produces a client method that cannot take
  them — which happened twice in this project (8.1 and 8.3). `npm run openapi` and
  `tools/gen_dart_client.py` must run **together**.
- **The API is the only way to the data.** Clients hold no copy they trust; the
  offline queue is a to-do list, not a database of record.

---

## 3. The hierarchy, and the one rule

Seven levels, with **Admin above** them all:

```
Admin  →  Country  →  Region  →  Province  →  Zone  →  Area  →  Parish
```

The database enum is `org_level`: `country, region, province, zone, area, parish`.
Each unit has an `ltree` `path` (e.g. `ng.lagos.ikeja.zone1.area1.parish1`). A parent
is exactly **one** level above its child, and the API refuses anything else.

**The rule, which everything else follows from:** what you may *read* is
`path <@ your_unit.path` — your unit and everything below it. Never siblings, never
parents. What you may *write* is your own unit only. Admin reads everything.

That rule is implemented **in the database**, as Row-Level Security policies, not in
service code. A new route that forgets to filter is therefore still safe — which is
the point, and the reason the policies are treated as part of the API surface.

---

## 4. The data model

25 tables across 21 migrations (`apps/api/src/db/migrations/`). Grouped by what they
are for:

**People and the church**

| Table | Holds |
|---|---|
| `org_units` | The hierarchy: one row per unit, `ltree` path, level |
| `users` | Accounts: role, phone, email, unit; lockout counters (`016`) |
| `converts` | A soul won: name, phone, stage, decision date, consent flag, owner unit |
| `members` | Someone planted in a parish; `stage_history` records the stages passed |

**The work**

| Table | Holds |
|---|---|
| `followup_tasks` | Who to visit or call, when, and whether it was done |
| `followup_logs` | What happened on a follow-up |
| `tracts` / `tract_shares` / `tract_views` | A tract, a share link, and whether it was opened |
| `unit_stats` | The roll-up cache the dashboards read (`017`–`019`) |

**Sessions and security**

| Table | Holds |
|---|---|
| `refresh_tokens` | `sha256(token)` — a peppered HMAC, never the token |
| `otp_codes` | `sha256(code)`, expiry, attempt count |
| `audit_logs` | Who read or changed personal data |
| `security_settings` | Server-side settings that survive a misconfiguration (`016`) |

**Privacy (NDPR/GDPR)**

| Table | Holds |
|---|---|
| `consent_events` | Consent given or withdrawn, with the wording version |
| `erasure_requests` | A removal request, its path and outcome |
| `retention_policy` | How long each table is kept, and why (`015`) |

**Messaging and sync**

| Table | Holds |
|---|---|
| `message_usage` | SMS/WhatsApp spend per channel, per month, against the cap |
| `device_tokens` | Push tokens |
| `sync_events` / `sync_conflicts` | The offline outbox and anything two devices disagreed about (`014`) |

**Phase 8 additions**

| Table | Holds |
|---|---|
| `feedback` | A message a user sent from the app (`021`) |
| `feature_request` / `feature_request_vote` | An idea, and one vote per person per idea |

`feature_request_vote` exists because "one vote per person" **cannot** be a unique
index on `feature_request` itself — the obvious `(user_id, id)` can never collide
(D-63). If you are adding a table in this schema, that is the trap to know about.

---

## 5. Roles and what each can do

`user_role` enum: `ADMIN`, `COUNTRY_LEADER`, `REGION_LEADER`, `PROVINCE_LEADER`,
`ZONE_LEADER`, `AREA_LEADER`, `PARISH_PASTOR_ADMIN`, `SOUL_WINNER`, `FOLLOWUP_WORKER`.

| Role | Belongs to a unit? | Sees | Notable powers |
|---|---|---|---|
| `ADMIN` | **no** (`org_unit_id IS NULL`) | everything | Everything: create/move units, the inbox, KPI report, `/operations`, retention |
| `COUNTRY_LEADER` … `AREA_LEADER` | yes | their subtree | Create records in their own unit; read the subtree |
| `PARISH_PASTOR_ADMIN` | yes, a parish | the parish | The daily work: converts, follow-ups, members |
| `SOUL_WINNER` | yes | their unit | Record converts; send feedback; the idea log |
| `FOLLOWUP_WORKER` | yes | their unit | Follow-up tasks |

Two rules enforced by a CHECK constraint, not by hope: an `ADMIN` has no unit, and
every other role **must** have one.

`docs/PERMISSION_MATRIX.md` has the per-screen view; that is the authority for what a
button does.

---

## 6. The API, every module

`apps/api/src/`, 19 modules, all mounted in `app.module.ts` (which also registers
`HealthController` directly, without a module of its own):

| Module | Route prefix | What it is for |
|---|---|---|
| `auth` | `/auth` | OTP request/verify, login, refresh, password change, logout |
| `users` | `/users` | Accounts, `/users/me` |
| `org-units` | `/org-units` | The hierarchy: create, move, children, stats |
| `converts` | `/converts` | The soul-winning records, batch create, promote |
| `members` | `/members` | Members, CSV export, import |
| `followup` | `/followup` | Tasks, summary, complete, escalate |
| `tracts` | `/tracts`, `/t` | Tracts, share links, analytics; `/t/:token` is public |
| `dashboards` | `/dashboards` | The per-unit dashboards, `/dashboards/export` |
| `stats` | `/stats` | `unit_stats`, and `/verify` which compares cache to live |
| `admin` | `/admin` | Countries, regions, `/admin/summary` |
| `privacy` | `/privacy` | Consent, retention, export, erase |
| `integrations` | (service) | SMS/WhatsApp providers, quota, `MESSAGE_CHANNELS` |
| `sync` | `/sync` | Status and conflicts for the offline queue |
| `releases` | `/releases` | `/releases/latest` — what the updater reads |
| `health` | `/health` | Liveness. **Public.** |
| `kpis` | `/kpis` | 8.1: the Directorate report, CSV/Excel export |
| `monitoring` | `/metrics`, `/operations` | 8.2: Prometheus text; the graded Admin report |
| `feedback` | `/feedback`, `/feature-requests` | 8.3: messages, the idea log |

**Public routes** (no session): `/health`, the `auth` endpoints needed to obtain one,
`/t/:token`, `/releases/latest`, `/metrics`. Everything else needs a bearer token.

The API contract is `apps/api/openapi.json` (regenerate with `npm run openapi`).
`npm run openapi` starts the app to build the document, so a decorator that breaks the
schema costs the docs UI and not the server (`main.ts` catches it deliberately).

---

## 7. The three clients

One Flutter codebase, `apps/mobile_desktop`, built for Android, iOS and Windows.
Screens live in `lib/features/<area>/`; navigation is `lib/router/app_router.dart`;
every string is in `lib/common/language.dart` (487 keys × 6 languages — **a new
string with no translation fails `tools/check_i18n.py`**).

| Feature area | Screens |
|---|---|
| `auth`, `splash` | Sign-in (phone OTP or Admin email), forced password change |
| `dashboard` | The roll-up figures, drill-down into children |
| `converts`, `members` | The records and their forms |
| `followup` | Today's list |
| `tracts` | Sharing and analytics |
| `units` | The hierarchy, Admin |
| `privacy` | Consent, export, erase |
| `admin` | Message spend, KPI report |
| `feedback` | Send feedback, the idea log, the Admin inbox (8.3) |
| `help`, `shell` | The tour, the navigation |

The phone shows four bottom-bar destinations and puts the rest behind "More" (A-23),
because six labelled items do not fit a 360 dp screen.

---

## 8. Background behaviour

**Dashboards do not count live.** They read `unit_stats`, maintained by triggers and
rebuilt on read when older than an hour (`017`–`019`). Counting live took 4.4–8.2 s at
475,000 converts against a 2 s budget. `GET /stats/unit/:id/verify` compares the cache
against a live count, and the hierarchy suite asserts they agree.

**Offline writes queue.** `sync_events` is the outbox; two devices disagreeing is a
`sync_conflict` row, not a silent overwrite. "Queue health" in `/operations` means this
outbox (D-59). **Background jobs** are separate (slice 6, D-81): BullMQ on Redis runs push
dispatch every minute, follow-up escalation hourly, and the device-token purge and dashboard
refresh daily. They are not reported on `/operations`.

**Message caps are real.** `message_usage` records spend per channel per month;
`MessageQuotaService` refuses a send at the cap and records the rejection, which is
why any rejection makes `/operations` critical.

---

## 9. Security and privacy, as built

- **RLS is the access control.** Service code also checks, but the policy is what
  cannot be bypassed.
- **Consent before storage.** A convert cannot be created without `consent_given` and
  a timestamp.
- **Tokens.** Access tokens are JWTs signed by `JWT_SECRET` (15 min). Refresh tokens
  are stored as `sha256(token)`, an HMAC keyed by **`TOKEN_PEPPER`** — so that pepper
  is what ends sessions; rotating `JWT_SECRET` alone does not (D-66).
- **Lockout.** Failed logins are counted in the database, not memory, so a restart
  does not reset a brute-force attempt (`016`).
- **Erasure is real but not total.** Automated erase covers the tables; a person's
  name written in free text (a feedback message) is a manual step. Stated rather than
  implied — see `docs/MAINTENANCE.md` §6.2 and A-32.
- **The device store is an app-private file, not encrypted** (A-20). Known, and the
  annual audit is asked to judge whether it stays acceptable.

---

## 10. Where every credential lives

**Not the values.** Each lives in exactly one of these places:

| Credential | Where | Set by |
|---|---|---|
| `AWS_DEPLOY_ROLE_ARN`, `AWS_REGION` | GitHub → Actions **secrets** | owner |
| `DATABASE_ADMIN_URL`, `DATABASE_URL` | GitHub **environment** secrets + SSM `/goye-{env}/db/*` | owner |
| `JWT_SECRET`, `TOKEN_PEPPER` | SSM `/goye-prod/*`, `SecureString` | owner |
| `TERMII_API_KEY` / `TWILIO_*` | SSM `/goye-prod/integrations/*`, `SecureString` | owner |
| `GOYE_SENTRY_DSN` | GitHub Actions secret → passed as `--dart-define` at build | owner |
| `ANDROID_KEYSTORE_BASE64`, passwords | GitHub Actions secrets | owner |
| Windows signing certificate | GitHub Actions secrets | owner |
| Apple certificates / profiles | Apple Developer account + CI secret | owner |
| Release catalogue (`RELEASE_*`) | terraform variables in `env/prod.tfvars` | whoever cuts a release |
| Local development | `apps/api/.env` (never committed; `.env.example` lists the keys) | developer |

`docs/CREDENTIALS_NEEDED.md` is the authority, including which of these are **not yet
supplied** — ten of them, which is why there is no production deployment.

**There is no secret in this repository.** If you find one, that is an incident.

---

## 11. Build and release

The full process is `docs/RELEASES.md`. This is the command each platform actually
runs in CI, so a local build matches:

### Android

```
flutter pub get
flutter build appbundle --release \
  --dart-define=GOYE_SENTRY_DSN="$GOYE_SENTRY_DSN" \
  --dart-define=GOYE_VERSION="$VERSION" \
  --dart-define=GOYE_API_URL="${{ vars.GOYE_API_URL }}"
# and, for a phone with no Play access:
flutter build apk --release   (same defines)
```

Two artefacts on purpose: the `.aab` for Play internal testing, and `goye-pilot.apk`
for the leader who has no Play account — which, for most of the pilot, is the primary
route, not a fallback. Signing needs `ANDROID_KEYSTORE_BASE64`; without it
`android-release.yml` **fails on purpose** (D-44), because an unsigned artefact that
looks signed is worse.

### Windows

```
flutter build windows --release `
  --build-name=$ver --build-number=$buildNo `
  --dart-define=GOYE_VERSION=$ver --dart-define=GOYE_BUILD=$buildNo `
  --dart-define=GOYE_API_URL=...
```

The version is read from `pubspec.yaml` by the workflow (D-38), not passed by hand, so
the app and the installer cannot disagree. The installer is then compiled and signed;
`tools/verify_installer.py` checks the hash that `/releases/latest` publishes, so a
download the app would refuse is caught at build time.

### iPhone

```
flutter build ipa --release --export-options-plist=ExportOptions.plist
```

**This has never been run to a signed artefact.** `ios.yml` builds and tests on a
macOS runner — proving the code compiles and its tests pass on that platform — but
producing a signed `.ipa` needs an Apple Developer account, certificates and
provisioning profiles that are owner-only and **not supplied**
(`CREDENTIALS_NEEDED.md` #6). `/releases/latest` has an `ios` entry pointing at a
TestFlight URL that has never been exercised. Treat iOS as **compiles, untested on a
device, undistributed**.

---

## 12. Runbooks

| Situation | Document |
|---|---|
| Deploy, roll back, restore | [`DEPLOY_RUNBOOK.md`](DEPLOY_RUNBOOK.md) |
| Routine upkeep, rotation, data requests, audit | [`MAINTENANCE.md`](MAINTENANCE.md) |
| Cutting a release, changelog | [`RELEASES.md`](RELEASES.md) |
| Installing on a phone / PC | [`INSTALL_ANDROID.md`](INSTALL_ANDROID.md), [`INSTALL_WINDOWS.md`](INSTALL_WINDOWS.md) |
| Compliance, breach, retention | [`COMPLIANCE.md`](COMPLIANCE.md) |
| How the figures are defined | [`KPI_DEFINITIONS.md`](KPI_DEFINITIONS.md) |
| Why the system is the way it is | [`DECISIONS.md`](DECISIONS.md) |
| What was assumed | [`ASSUMPTIONS.md`](ASSUMPTIONS.md) |

---

## 13. Known limitations, in one place

Collected so nobody has to find them one at a time. Each is recorded where it is
argued as well.

| Limitation | Reference |
|---|---|
| No PDF export of the KPI report (CSV and Excel only) | A-29 |
| No Prometheus/Grafana dashboard or paging; `/metrics` is served by the API | D-59 |
| `/metrics` counters are per instance and reset on restart | A-30 |
| The app reports `0.8.0` as of the Phase 8 close — correct now, but **no release has shipped**, and there is still no `v0.5` tag | A-31, `RELEASES.md` |
| The spend/health SQL has unit tests and a CI probe, not a live database run | `PROGRESS.md` 8.2 |
| No production deployment; `terraform apply` never run against a real account | `PROGRESS.md` |
| iOS compiles and tests; no device run, no signed artefact | §11 |
| Device store is not encrypted | A-20 |
| No Dependabot/Renovate; dependency updates are a manual monthly pass | `MAINTENANCE.md` §4 |
| `COMPLIANCE.md` §7.3 misdescribes `JWT_SECRET` rotation | D-66 |
| "Within 24 hours" is measured to the day, not the hour | A-27, D-31 |
| No SMS provider supplied: login is mocked, codes print to the log | `CREDENTIALS_NEEDED.md` #3 |

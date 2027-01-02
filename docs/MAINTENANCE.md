# Maintenance runbook

For whoever keeps Go-Ye running after the pilot. Everything here is a procedure
someone can follow under pressure, with the reason it is written that way.

Deep detail lives in the document named beside each section; this file is the map,
the routine calendar, and the things that are easy to get wrong.

**Nothing in this file contains a secret.** Where a secret lives is stated; its
value is in the place named, and the owner-only list is
[`CREDENTIALS_NEEDED.md`](CREDENTIALS_NEEDED.md).

---

## 1. Routine calendar

| When | What | Section |
|---|---|---|
| Every deploy | Watch the smoke test; roll back if it fails | [`DEPLOY_RUNBOOK.md`](DEPLOY_RUNBOOK.md) §3 |
| Weekly | Read `/operations` as Admin — one report, three grades | §7 |
| Monthly | Dependency update pass and a green CI run on the result | §4 |
| Monthly | Retention run, human-confirmed | §6.1 |
| Monthly | Check the restore drill still passes in CI | §2.3 |
| Quarterly | Confirm a backup can actually be restored — not just that PITR is on | §2.2 |
| Quarterly | Rotate the SMS/WhatsApp provider keys | §5.2 |
| Annually | Independent security audit | §9 |
| On a request | Data export or erasure within 30 days | §6.2 |
| On an incident | Breach procedure | §8 |

The quarterly and annual items are the ones that get skipped, because nothing
breaks when they are. That is the reason they are in a table with a season.

---

## 2. Backups and restores

### 2.1 What is backed up, and for how long

| Environment | Retention | Multi-AZ | Deletion protection |
|---|---|---|---|
| Production | **30 days** point-in-time (`db_backup_retention_days = 30`) | **yes** (`db_multi_az = true`) | **yes** (`deletion_protection` is set whenever `environment == "prod"`) |
| Staging | **7 days** | no | no |

These are the values in `infra/terraform/env/prod.tfvars` and `staging.tfvars`, not
aspirations. **30 days is chosen for a reason**: it is long enough to investigate an
incident that is only noticed weeks later, which is the NDPR expectation. Do not
lower it to save money without writing down why.

Multi-AZ is on in production because *"a single-AZ primary is unavailable for the
length of a restore — including Sunday morning"* (the comment in `variables.tf`).
Sunday morning is when this system is used most.

**What is not backed up by this:** the S3 objects behind tract images live in a
bucket; check its versioning in the terraform output before assuming. TestFlight and
Play Store artefacts are re-buildable from a tag.

### 2.2 Restoring — the procedure

Full detail is in [`DEPLOY_RUNBOOK.md`](DEPLOY_RUNBOOK.md) §4. The four things that
go wrong:

1. **Restoring into the source database proves nothing.** Counts trivially match.
   Always restore into a *separate* instance or database. The drilled procedure
   (`infra/scripts/test-restore.sh`) does this and is the reference.
2. **Re-grant the application role.** A restored instance carries no `goye_app`
   privileges beyond the snapshot. Skip this and every request fails closed with an
   empty result set — which looks exactly like "the data is gone" and is not.
3. **Point the parameters at the new instance.** `DATABASE_URL` and
   `DATABASE_ADMIN_URL` live in SSM (`/goye-prod/db/*`); redeploy so the tasks pick
   them up.
4. **Do not delete the broken instance for a day.** Once it is gone, your fallback
   is gone too.

### 2.3 Prove it, quarterly

A backup nobody has restored is a hope. In CI, `infra.yml` runs a restore drill;
confirm it is still green and has run recently — an unused workflow that is not
failing is not the same as a procedure that works.

**What the drill does not cover:** it proves the *dump and restore* mechanics
against the schema as it exists in CI. It does not prove RDS point-in-time recovery
against the production instance. That is a quarterly manual step: restore to a
scratch instance, connect, count three tables, drop it.

---

## 3. Schema migrations

Migrations are files in `apps/api/src/db/migrations/`, applied in filename order and
recorded in `schema_migrations`. They are **one-way**: there are no `down` files, and
adding one is not the fix for a bad migration (§3.2).

### 3.1 Adding one

1. Number it after the highest existing file (currently `021_feedback.sql`).
2. Make it **idempotent** — `IF NOT EXISTS`, `OR REPLACE`, `DROP POLICY IF EXISTS`
   before `CREATE POLICY`. Every existing migration is, and a migrate step that can
   only run once is a migrate step that fails on a re-run.
3. Run it against a real PostgreSQL **and then make a constraint fail on purpose**.
   This is how the vote-table bug was found in `021`: the "one vote per user" unique
   index was on `(user_id, id)` where `id` is the primary key — perfect SQL that
   could never reject anything. Only trying the illegal insert found it.
4. Note anything the build sandbox cannot exercise. `021` needed no `ltree` GiST
   opclass, so it *could* be tested there; the full schema could not, because this
   PostgreSQL has no `ltree`.

The deploy workflow runs migrations **before** the new tasks start (§1 of the deploy
runbook) for a reason: new code against an old schema is the classic outage.

### 3.2 A migration went wrong

Code rolls back; schema does not. So:

1. **Read the migration first.** Most are additive and an older image runs against
   them fine. Anything that dropped or renamed a column is not.
2. If it is not safe, the fastest correct answer is usually a **forward fix** — a
   small commit that adapts the code to the new schema.
3. Restoring the database to undo a migration is the last resort, and it loses
   everything written since the backup. Say so out loud before choosing it.

---

## 4. Dependency updates

Nothing here updates itself: there is **no Dependabot or Renovate config** in this
repository. That is a choice with a cost, and the cost is this section being done by
hand, monthly.

| Ecosystem | Files | Pinned by |
|---|---|---|
| API | `apps/api/package.json` (`@nestjs/core` ^10.4, `pg` ^8.23) | caret ranges; `package-lock.json` is the real pin |
| App | `apps/mobile_desktop/pubspec.yaml` | caret ranges; `pubspec.lock` |
| Runtimes | Node **22** (`Dockerfile`, `api.yml`), Flutter **3.47.8** (`flutter.yml`) | exact |
| Infrastructure | `infra/terraform/**` | provider constraints in `versions.tf` |

### 4.1 The monthly pass

1. `cd apps/api && npm outdated`. Update **patch and minor** first, on their own.
2. `npm ci && npm run build && npx jest && npx eslint src --max-warnings=0`.
3. `npm run openapi` **and** `python3 tools/gen_dart_client.py` **together** — a
   dependency bump can change the emitted spec, and regenerating one generated
   artefact without the other leaves the client describing an API that no longer
   exists. This has bitten this project before.
4. For the app: `flutter pub outdated`, then `flutter analyze` and `flutter test`.
   **This sandbox has no Dart SDK** — CI is the only compiler for Dart, so push and
   read the run rather than believing a local "it looks fine".
5. Major versions are their own change, with their own commit, so a revert is one
   commit.

### 4.2 What "safe to update" means here

The gate is **all push-triggered workflows green on the updated commit**, not "the
tests passed locally". A dependency bump that changes the emitted OpenAPI and
therefore the Dart client is not a safe bump even if the API's own tests pass.

---

## 5. Key rotation

### 5.1 The two the API holds

| Variable | What it signs | Rotating it does |
|---|---|---|
| `JWT_SECRET` | access tokens (15 min, `JWT_EXPIRES_IN`) | every **access** token becomes invalid within 15 minutes; clients refresh and carry on |
| `TOKEN_PEPPER` | the HMAC behind `sha256()` in `auth.tokens.ts` — refresh-token hashes **and** OTP code hashes | every **refresh** token stops matching, so every session ends on its next refresh; outstanding OTP codes stop verifying |

**Correction worth knowing.** [`COMPLIANCE.md`](COMPLIANCE.md) §7.3 says rotating
`JWT_SECRET` "all sessions die immediately". That is **not quite true**, and the
difference matters in an incident:

- `JWT_SECRET` invalidates the *short-lived* access token. A client holding a valid
  refresh token gets a new access token seconds later.
- `TOKEN_PEPPER` is what ends a session, because refresh tokens are looked up by
  `sha256(token)` — an HMAC keyed by that pepper (`auth.tokens.ts`).

So **for a suspected token theft, rotate both**; rotating only `JWT_SECRET` buys you
fifteen minutes. The COMPLIANCE line is recorded as needing the same correction (see
§10).

### 5.2 Rotating anything

1. Rotate at the source (SSM Parameter Store, `SecureString`, `/goye-{env}/*`).
2. Roll the ECS service so tasks pick up the new value. **All tasks must restart** —
   a partially rotated fleet has some pods that accept the old token and some the
   new, which looks like random logouts.
3. Verify: sign in, then `GET /users/me`.
4. Record the date and what was rotated in the office log. Do not record the value.

Externals follow the same shape with their own consoles: SMS/WhatsApp provider keys
(quarterly), the Windows signing certificate (annual, or on expiry), the Android
keystore (**never** rotate — a new keystore means a new Play listing), Sentry DSN
(on disclosure only).

---

## 6. Data requests and retention

The API implements the rights; the *decision* to use them is a human one, in
[`COMPLIANCE.md`](COMPLIANCE.md) §7.2.

### 6.1 Monthly retention run

Human-confirmed on purpose — never automate it until there is a tested job and an
alert on failure.

1. Take a backup and record its id.
2. As Admin, `GET /privacy/retention/candidates` and compare with last month.
3. If the counts look right, run the retention SQL for the due tables.
4. Record date, tables, row counts, backup id in the parish office log.

### 6.2 A data-removal request

1. The worker opens the person's record → **Privacy** → *Remove my data*
   (`POST /privacy/{entity}/{id}/erase`), confirms, reads back what was cleared.
2. The audit row is written by the API. The office log carries the 30-day clock.
3. If the person is outside the local unit's scope, escalate to the unit above.
   Never ask a person to tell two different workers their data.

**Free-text is not covered by the erase.** A feedback message or an admin note can
name a person in prose, and no schema can find that reliably. A complete erasure for
someone who used the feedback button is a **manual read** of their messages
(`GET /feedback/mine` as them, or the Admin inbox filtered by `user_id`). This is
stated because a runbook that claims erasure is automatic would be a false assurance
in the one area where it matters most. (Recorded as A-32.)

---

## 7. Reading the operations report

As Admin, `GET /operations?windowHours=24` returns database health, sync-queue
health and SMS/WhatsApp spend against each cap, each graded `ok`/`warn`/`critical`,
with the overall status the **worst** of them. `GET /metrics` is Prometheus text for
a scraper — there is no dashboard and no paging in this repository (D-59).

What a grade means here:

| Signal | `warn` | `critical` |
|---|---|---|
| Database latency | **200 ms** (`dbLatencyWarnMs`) | **1000 ms** (`dbLatencyCriticalMs`), or unreachable |
| Schema | — | `schemaReady()` false — migrations have not been applied |
| Sync conflicts | **5%** of sync events (`conflictWarnPct`) | **20%** (`conflictCriticalPct`) |
| Spend vs cap | **80%** of the channel's monthly cap (`spendWarnPct`) | 100%, or **any** message rejected |

Two things to know before trusting a number:

- Counters are **per instance and reset on restart** (A-30). Read rates, not totals.
- "Queue health" is the **sync outbox**. The background jobs (BullMQ on Redis, slice 6,
  D-81) are separate and log one line per run: `job=<name> outcome=ok ...`. Search the API
  log for `outcome=failed` (D-59 covers the outbox).

---

## 8. Incident: suspected breach

[`COMPLIANCE.md`](COMPLIANCE.md) §7.3 has the legal clock. The technical order:

1. **Contain.** Deactivate the account (`PATCH /users/:id`), rotate **both**
   `JWT_SECRET` and `TOKEN_PEPPER` (§5.1 — the second is what actually ends
   sessions).
2. **Establish scope** from `audit_logs` and `consent_events`: which records, how
   many people.
3. **Notify** within 72 hours of becoming aware (the Directorate's data-protection
   contact; NDPC if risk is likely).
4. **Record** what happened and what changed, in `COMPLIANCE.md`.

Do not delete logs while investigating, including the ones that embarrass you.

---

## 9. The annual independent security audit

The brief asks for it as a checklist. It is **not something this project can perform
on itself** — an audit by the people who wrote the code is a review, not an audit.
What follows is the brief an external reviewer is handed.

**Scope to hand over:** the API (`apps/api/src`), the database schema and RLS
policies (`apps/api/src/db/migrations/`), the three clients, and the infrastructure
(`infra/terraform`).

**The questions to ask, in order of what would hurt most:**

1. **Does any read path cross a unit boundary?** The whole access model is
   `path <@ user_unit.path` in RLS. Try to break it: a leader reading a cousin
   parish, an Admin token scoped down, a move that reparents a subtree and leaves
   rows readable by the old branch.
2. **Is personal data reachable without a session?** The `@Public()` routes are, by
   file: `health` (`/health`), `auth` (OTP request/verify, login, refresh — public
   because you cannot log in with a session you do not have), `tracts` (`/t/:token`,
   a shared tract), `releases` (`/releases/latest`) and `monitoring` (`/metrics`).
   `t/:token` deserves the longest look: an unguessable token is the entire control,
   and the token is in a URL a stranger can be sent.
3. **Can consent be bypassed?** `consent_given` must be true and timestamped before
   a convert is stored; check the create path and the bulk import.
4. **Is erasure complete?** §6.2's free-text gap is the known answer; the audit
   should say whether that is acceptable and how the manual step is evidenced.
5. **Secrets.** Anything in `git log`, a Docker layer, a client bundle, or a
   committed `.env`. `git log -p | grep -i` the obvious names; check image history.
6. **Dependency exposure.** `npm audit` and `flutter pub outdated` on the deployed
   pins; note that an unfixed advisory with no reachable path is a finding, not
   necessarily a blocker.
7. **The client stores.** A device store is an app-private file, not encrypted
   (A-20). Confirm whether that is still acceptable for the data now held.

**What to do with the result:** findings go in `docs/SECURITY.md` with severity, owner
and date. A finding with no owner does not get fixed.

---

## 10. Known corrections owed to other documents

Recorded here so they are not lost, rather than silently editing a document another
phase signed off:

| Document | Says | Should say | Status |
|---|---|---|---|
| `COMPLIANCE.md` §7.3 | rotating `JWT_SECRET` makes "all sessions die immediately" | ends *access* tokens; `TOKEN_PEPPER` is what ends sessions | **corrected** — D-66, D-69 |
| `RELEASES.md` | app version is `0.5.0+5` while the code is at Phase 8 | needs the bump; no `v0.5` tag exists | **corrected** — A-31 (no `v0.5` tag is deliberate, D-65) |
| `ASSUMPTIONS.md` A-20 | device store is an app-private file, not encrypted | still true; the audit should decide if it stays acceptable now that feedback stores names | open — §9 |

---

## 11. Adding a new country

No migration, no code. A country is an org unit at the top of the hierarchy
(`POST /org-units`, Admin only, `level: country`, `name`, optional `code`).

1. **Create the country.** Admin → `POST /org-units` with `level: COUNTRY`.
2. **Create its regions** as children (`parentId` = the country's id).
3. Onboard parishes under them (§12). The hierarchy is strictly Admin > Country >
   Region > Province > Zone > Area > Parish; a parent is exactly one level above its
   child, and the API refuses a unit at the wrong depth.
4. **Check the roll-ups.** `GET /stats/unit/:id/verify` compares the cached figures
   against live counts. A new branch with no data should show zeros, not errors.
5. **Currency, language and SMS sender** are configuration, not schema — the
   language list is fixed (EN/YO/HA/IG/FR/PCM) and a new country outside those six
   needs a translation pass before it is useful, not just a row.

## 12. Onboarding a new parish

1. Admin creates the parish unit under its area (`POST /org-units`).
2. Create the parish's first leader user and assign them to that unit.
3. They sign in by phone OTP — **this needs a live SMS provider**. With
   `SMS_PROVIDER=mock` the code is printed to the API log and nobody can sign in
   from a real phone (`CREDENTIALS_NEEDED.md` #3).
4. Their dashboard should be empty, not an error. Confirm with
   `GET /dashboards/me`.
5. A parish appears in the KPI "parishes onboarded" count only once it has
   **registered a convert itself** — being assigned one does not count (A-28). Say
   this to the leader, or the first monthly report will look wrong to them.

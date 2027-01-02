# Owner actions — what only a human can do

**Everything in the build that can be done without you, is done. This is the list of
what cannot be.**

Every item below needs something that is not software: an account, a payment, a
credit card, a signature, or a legal decision. None of them is a failure of the build
— they are the boundary of it. Each has: what to provide, where it goes, the command
or workflow that proves it, and **what a success looks like**.

Status: **all four are ready, waiting on owner.** Nothing is blocked on code. Two further items (5 and 6) are added by slice 2.

---

## 1. A cloud account, so the staging and production APIs exist

**Why it blocks other things:** items 2 and 3b need a deployed instance, and the
compliance rows 4.3 (TLS) and 4.4 (encryption at rest) are ✅ *in configuration* and
never `apply`-ed. Until this runs, real traffic is plain HTTP.

### What to provide

An AWS account (the terraform targets AWS; a different cloud means rewriting
`infra/`, which is a change of plan, not a config tweak) with:

- An IAM user or role for Terraform: `AmazonRDSFullAccess`,
  `AmazonECS_FullAccess`, `AmazonS3FullAccess`, `CloudFrontFullAccess`,
  `ElasticLoadBalancingFullAccess`, `IAMFullAccess`.
- A budget alert at whatever ceiling you can live with. The default sizing in
  `infra/` is not free; read `infra/README.md` before applying.
- Two names, e.g. `api.staging.goye.ng` and `api.goye.ng`, with DNS you control.

### Where it goes

In **GitHub**, in the repository's Settings → Secrets and variables → Actions. (This is
GitHub's settings page, not a screen in the Go-Ye app — the app has no Settings screen
and never has.)

| Kind | Name | Value |
|---|---|---|
| Secret | `AWS_ACCESS_KEY_ID` | the access key |
| Secret | `AWS_SECRET_ACCESS_KEY` | the secret |
| Secret | `AWS_REGION` | e.g. `eu-west-1` |
| Variable | `GOYE_STAGING_HOST` | the hostname once it exists |

And a real `JWT_SECRET` and `TOKEN_PEPPER` — **generate them, do not reuse the
development values.** The API now refuses to start in production with the dev pepper
(D-69), which is the guard working.

```bash
openssl rand -base64 48    # JWT_SECRET
openssl rand -base64 48    # TOKEN_PEPPER
```

### The command

```bash
gh workflow run deploy.yml -f environment=staging
```

### What proves it worked

1. **Deploy.yml is green** in the Actions tab.
2. This returns HTTP 200 with `{"status":"ok"}`:
   ```bash
   curl -fsS https://api.staging.goye.ng/health
   ```
3. TLS is real — this exits 0 and prints `TLSv1.3`:
   ```bash
   curl -fsS -o /dev/null -w '%{ssl_verify_result}' https://api.staging.goye.ng/health
   openssl s_client -connect api.staging.goye.ng:443 -tls1_3 </dev/null | grep Protocol
   ```
4. `GET /openapi.json` on the deployed host returns 72 paths.
5. Back in `docs/COMPLIANCE.md` §9.2, rows 4.3 and 4.4 move from "configured, never
   applied" to simply green. **Update those two rows when this item completes.**

---

## 2. A load test on the deployed instance — the 10,000-user figure

**Why it is here:** `docs/LOAD_TEST_RESULTS.md` records 100 users at p95 173 ms and
1,000 users at p95 1.9 s on a 2-vCPU box with the full 1M-row fixture. The 10,000-user
run was **attempted and failed** — pool exhaustion at `DbService.asUser`, 500s on
`/dashboards/me`. That is a sizing decision with a price, so it is yours.

### What to provide

A deployed instance sized for it. From the measured failure, the minimum is:

- **≥ 8 vCPU** for the API, **more than one API process** behind the load balancer,
  each with its own connection pool (a single process caps total concurrency).
- RDS `db.r6g.xlarge` or larger, with `max_connections` ≥ 400, or **PgBouncer** in
  front. PostgreSQL's default 100 connections is not enough for 10,000 users and is
  the second thing that will fail.
- If the cost is unacceptable, that is a legitimate answer: record the number you
  *are* willing to promise, and the figures in `LOAD_TEST_RESULTS.md` stand as "this
  is what a small box does".

### Where it goes

Nothing to install. The runner is `tools/load-test.sh` and it takes the target as an
environment variable.

### The command

```bash
GOYE_TARGET=https://api.staging.goye.ng \
DATABASE_URL="$STAGING_DATABASE_URL" \
./tools/load-test.sh 10000
```

Run `100` and `1000` against the same target first — if those are slower than the
local figures, the network or the instance is the problem, not the scale.

### What proves it worked

1. The output's header line reads `profile : 10,000 named users` **and**
   `spec figure: YES — this is the 10,000-user profile the brief specifies`.
2. Every scenario says `PASS`, and no `non-2xx responses` block appears.
3. The context block printed the real CPU count and row counts — paste it too.
4. Copy the table into `docs/LOAD_TEST_RESULTS.md` under a new heading with the date,
   and change the "not been met" sentence at the top of that file.

**If it fails, that is a real result.** Record it with its cause, exactly as the
2026-12-10 failure was recorded. A failed run with a diagnosis is worth more than an
unrun plan.

---

## 3. Apple Developer account + a macOS runner — the iOS leg

**Why it is here:** iOS cannot be compiled on Linux. `ios.yml` is written, complete,
and gated on a repository variable; it has never produced a signed `.ipa`.

### What to provide

1. An **Apple Developer Program** membership, **US$99/year**, enrolled as an
   organisation (a personal account cannot publish under the Directorate's name and
   cannot be converted later). Organisation enrolment needs a D-U-N-S number and takes
   24–48 hours.
2. The **Team ID** (10 characters) from the developer portal.
3. A distribution certificate + a provisioning profile, base64-encoded.
4. An App Store Connect API key (Key ID, Issuer ID, `.p8` file).

### Where it goes

Full click-by-click detail in **`docs/IOS_RELEASE_STEPS.md`** — steps 1 to 4 build the
credentials, step 5 puts them in GitHub.

Summary of what goes into GitHub's Settings → Secrets and variables → Actions (again,
GitHub's page, not the app):

| Kind | Name |
|---|---|
| Secret | `IOS_CERTIFICATE_P12`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISIONING_PROFILE` |
| Secret | `APPSTORE_KEY_ID`, `APPSTORE_ISSUER_ID`, `APPSTORE_PRIVATE_KEY` |
| Secret | `GOYE_GATE_EMAIL`, `GOYE_GATE_PASSWORD` (same gate account Android uses) |
| Variable | `IOS_TEAM_ID` |
| Variable | **`IOS_SIGNING_READY` = `true`** ← this is the switch |

### The command

Actions → **iOS — build, sign and upload** → *Run workflow*, with `upload_testflight`
ticked. Or `gh workflow run ios.yml -f upload_testflight=true`.

### What proves it worked

1. Job `iOS compile (no signing)` is green — this already runs today and proves the
   code compiles for Apple's platform.
2. Job `iOS sign, export .ipa, TestFlight` is green, and its log shows
   `ipa: … (<n> bytes)` with n > 1,000,000.
3. The `goye-ios-ipa` artefact downloads from the run page.
4. **TestFlight shows the build as "Ready to Test"** — not merely "Processing". A
   binary can pass CI and still be rejected here.
5. **Install it on a real iPhone, sign in, and see the same figures as Android.**
   Only this step makes 8.7's iOS leg true. Update `PROGRESS.md` and
   `docs/PHASE_8_VERIFICATION.md` §5 when it happens.

---

## 4. Sign `COMPLIANCE.md` §9

**Why it is here:** it is a legal attestation. No engineer can sign it, and §9.1 point
3 — that the legal wording is approved — is specifically not something the build team
can assert.

### What to provide

Three people, having read the document:

| Role | Closes which open rows |
|---|---|
| Director, RCCG Evangelism Directorate | 1.5 (member form consent), 2.8 (country contacts), 5.1 (privacy policy placement), 6.2 (postal address), 6.5 (incident tree), 6.6 (training module) |
| Data protection contact | 6.3 (provider DPA wording), and the breach procedure in §7 |
| Infoflex lead | 1.6 (`guardian_consent` field), 3.4 (retention job), 4.5, 4.10, 5.4 |

### Where it goes

`docs/COMPLIANCE.md` §9.3 — the three rows. Print, sign, scan; also replace the status
line "UNSIGNED as of 2026-12-10" with the date.

### What proves it worked

1. All nine cells in the §9.3 table are filled — name, signature and date per row.
2. The status line below the table says signed, with the date.
3. The signed scan is filed with the Directorate's records (not only in Git — Git is
   not a legal archive).
4. **8 of the 14 open rows block the pilot.** If a signatory declines to accept one of
   them, the pilot does not start until it is fixed. That is §9.4's rule, and it is
   deliberate.

---

## 5. PUSH-REQUIRED — Firebase project and credentials

**Status: not required for the pilot. Required before national rollout.**

The in-app notification is the pilot channel (decided, slice 2). Push is built behind
the same `MessagingService` door as SMS and email, and it is ready: with the three
settings below the app sends real pushes. Without them every push stays `pending`
and the in-app row is the only delivery.

### What to provide

1. A Firebase project, with Cloud Messaging enabled.
2. A service account with the "Firebase Cloud Messaging API Admin" role, and its
   JSON key.

### Where it goes

Environment variables on the API host (never in Git):

- `PUSH_PROVIDER=fcm`
- `FCM_PROJECT_ID` — the project id
- `FCM_CLIENT_EMAIL` — the service account's `client_email`
- `FCM_PRIVATE_KEY` — its `private_key` (literal `\n` sequences are accepted)

### The command

Then, as Admin: `POST /notifications/dispatch`. It returns `configured: true` and a
`sent` count once a device is registered.

### What proves it worked

1. `POST /notifications/dispatch` returns `"configured": true` and `"provider": "fcm"`.
2. A reassignment to a phone with the app installed shows the push on the device, and
   the row's `push_status` becomes `sent`.

### Status of the app side (slice 4)

- The app removes its push token from the server when the person signs out, and it
  will not finish signing out while the server refuses or cannot be reached. The
  device keeps its record until the removal succeeds, so it can be retried.
- **No token is issued yet.** The app has no push SDK and no Firebase app
  configuration in this build, so nothing is registered, and nothing is sent until
  the steps below are done.
- Needed in the app build, from the owner:
  - Android: `google-services.json` from the Firebase project, and the Firebase
    messaging plugin added to the app.
  - iPhone: `GoogleService-Info.plist` from the same project, plus the push
    capability on the Apple identifier (needs section 3).
  - Windows: the Firebase messaging plugin does not deliver to Windows desktop apps.
    Decide the Windows channel before the pilot: the in-app inbox only, or another
    service. This is an owner decision, not a code change.
- **Gap closed (slice 5): a different person's token on a shared phone.** When someone
  signs in on a phone, the phone registers its token and the server moves it to that
  person (migration 027, `device_token_register`). Every move writes one audit row
  (`device_token.takeover`: previous user, new user, time; no token value). The
  previous person can no longer see or remove it, and the row is not left behind.
  The app no longer needs to drop its record first.
- **Owner action: stale-token purge needs a run.** A token the push service reports as
  unregistered is deleted on the next dispatch. A token not refreshed in 60 days
  (`retention_policy`, `device_tokens`) is purged on the same run. Since slice 6 the
  API runs dispatch every minute and the purge daily by itself (§9), so no Admin needs to
  call `POST /notifications/dispatch` for this. The route stays for a manual nudge.

---

## 6. Migration 025 — test on the real production database role before the pilot

**Status: to do before the pilot.** Migrations 025 (`reassign_visibility_members`) and 027 (`device_token_takeover`) are
tested on the test database as the non-superuser app role, with RLS forced. It has
not been run against the production database role.

### What to do

Run migrations against a copy of production with the production role, then:
`GET /converts/:id` as a worker, as a pastor of the receiving parish, and as a sibling
parish (expect 200, 200, 404). Confirm that `convert_audit` is readable only by Admin.

Also for migration 027 (push token takeover): the takeover and purge functions run as the
schema owner, so the owner role must bypass row-level security (the same requirement as
`DATABASE_ADMIN_URL`). On the same copy, register a token as one user, then register it as
another: expect `outcome: taken_over`, one `device_token.takeover` row, and the first user
no longer able to see the token.

### What proves it worked

The three checks above, and a written note in the parish office log with the date and
the migration version.

---

---

## 7. Real-device check — Android, iPhone and Windows

**Status: to do before the pilot.** The builds pass in CI, and the widget tests run
on a test screen. None of the flows below has been run on a real phone or a Windows
PC. Run each list on a build from CI, on a real device, and record the result.

Use the same build number on all three. Upgrade the existing Windows install in
place; do not uninstall it, because the data in `%LOCALAPPDATA%\GoYe` must survive.

### Edit a decision (all three)

1. Sign in as a parish pastor. Open Converts, then a decision in your parish.
2. Tap Edit, change the phone number, tap Save changes. Expect "Changes saved."
3. Turn on airplane mode. Edit again, change the notes, save. Expect "Saved on this
   phone." Turn the network back on, reopen the decision, and check the notes.
4. Sign in as a follow-up worker assigned to a decision. Expect Edit to change the
   stage and the notes only, with the other fields greyed out.

### Reassign a decision (all three)

1. Sign in as an Area leader. Open a decision in your area and tap Reassign.
2. Pick a parish and a follow-up worker inside your area. Tap Continue. Expect the
   confirmation. Tap Reassign. Expect "Decision reassigned. The new worker has been
   notified."
3. Sign in as that worker on a second phone or account. Open Notifications. Expect
   "A decision was reassigned to you", with an unread count. Tap Mark as read; the
   count drops.
4. Refusal: reassign a decision to a parish outside your area (for example, a parish
   you were moved away from since the picker loaded). Expect "Not saved", with the
   reason, under the decision.

### The notifications inbox (all three)

1. The unread count shows on More (phone) or on the sidebar entry (Windows), and on
   the dashboard bell.
2. Pull down to refresh. Open an item: it marks as read and opens the decision.
3. Sign out while offline. Expect "Sign-out needs a connection first"; the person
   stays signed in. Sign out online; the next person sees no earlier notifications.

### Device-specific checks

- **Android:** back button closes the reassign sheet without saving; the count stays
  legible on the bottom bar.
- **iPhone:** at the largest Dynamic Type size the bottom bar shows icons only and
  the count is still visible; the keyboard does not hide the Save and Continue
  buttons.
- **Windows:** the sidebar count is visible at a narrow window width; the Edit and
  Reassign buttons wrap rather than overflow.

### What proves it worked

A dated note per device, with the build number, and a pass or fail for each numbered
step above. A failed step is a bug to fix before the pilot, not a note.

---

## 8. Native-speaker review of the translations

**Status: to do before the pilot.** Every string added in Slices 3 and 4 is listed in
`docs/TRANSLATION_REVIEW.md` (37 keys). The Yoruba, Hausa, Igbo and Nigerian Pidgin
text was written by the development team. It has not been checked by a native speaker.
The French text has not been checked by a fluent reader either.

### What to do

1. A native speaker for each of the six languages (English, Yoruba, Hausa, Igbo,
   French, Pidgin) reads every row of the table in that column.
2. Each row is accepted, or a replacement is written in the last column.
3. The accepted text goes into `apps/mobile_desktop/lib/common/language.dart`, and
   `python3 tools/check_i18n.py` must pass.

### What proves it worked

The review table has a reviewer name and a date on every row, and the check passes on
the corrected catalogue.

---

## 9. Scheduling (slice 6): what runs by itself, and what still needs a person

**Nothing that should happen automatically depends on an Admin calling an endpoint by
hand.** The API runs these jobs itself (BullMQ on Redis, `apps/api/src/jobs/`). They
start in production (`NODE_ENV=production`), or anywhere with `JOBS_ENABLED=true`.

### 9a. What runs by itself

| Job | When (Africa/Lagos) | What it does | Safe to run twice? |
|---|---|---|---|
| `push_dispatch` | every minute | sends pending pushes to registered phones; the in-app row is already stored | yes: a row is claimed in the database before it is sent |
| `followup_escalation` | hourly, at :05 | moves overdue follow-up tasks up the ladder, at most one step per task per 24 h | yes: a task escalated in the last 24 h is skipped |
| `device_token_purge` | daily, 02:15 | deletes push tokens not seen for 60 days (`retention_policy`) | yes: a second run removes nothing new |
| `unit_stats_refresh` | daily, 02:30 | recomputes the dashboard totals for every unit | yes: it recomputes the same figures |

Each job retries up to three times with backoff. Each run writes one line to the API log
with counts only (for example `job=push_dispatch outcome=ok sent=2 failed=0`), never names,
phones, or token values. After repeated final failures (three in a row for the minute and
hour jobs, two for the daily jobs), the job sends an alert to Sentry.

**What to check, once a week:** the API log has a line for each job, with `outcome=ok`.
Search the log for `outcome=failed`: a line there means a run gave up, and the Sentry
alert follows it.

### 9b. What stays manual, and who confirms it

These are **not** scheduled, on purpose. `docs/COMPLIANCE.md` §7.1 and §10 require a
person to confirm them before any row is deleted.

| Purge or task | Why it is manual | Who confirms | How often | Command and record |
|---|---|---|---|---|
| 24-month purge of `convert_audit` and `member_audit` | §7.1 and §10: a monthly, human-confirmed run | The parish Admin on duty, with a second person on the parish office log | Monthly | Take a backup and record its id; check `GET /privacy/retention/candidates`; run `SELECT purge_audit_older_than(730)`; record the date, row count and backup id in the parish office log |
| Monthly retention review (candidate counts against last month) | §7.1 steps 1, 2 and 4 | The parish Admin on duty | Monthly | Compare the counts with last month's log entry, then record the review |
| `audit_logs` (who opened a record), 7 years | Not purged at all. The retention period is an open decision for the data-protection officer (§9.5) | The data-protection officer | Decision needed once | Written decision recorded in `docs/COMPLIANCE.md` §9.5 |

The purge that does run automatically is the device-token purge (9a). It removes push tokens
only, and §3.6 of `docs/COMPLIANCE.md` documents it as automatic. Please confirm that
with the data-protection officer as part of item 4 (§9 signature).

### 9c. Production settings this needs

- `REDIS_URL`: the API refuses to start in production without it, unless `JOBS_ENABLED=false`.
  Set it to the Redis instance, which must be reachable from every API instance.
- `DATABASE_ADMIN_URL`: the jobs run as the schema owner, as the admin-pool connections
  do. The jobs refuse to start without it, because under row-level security they would
  silently do nothing.
- `SENTRY_DSN`: without it, the failure alerts are logged but not sent.

### What proves it worked

1. `docker compose up` (or the deployed staging), then the API log shows
   `jobs started: push_dispatch, followup_escalation, device_token_purge, unit_stats_refresh`.
2. Within a minute, the log shows a `job=push_dispatch outcome=ok` line.
3. The hierarchy suite's `scheduled-jobs` tests pass in CI (real Postgres and real Redis).

---

## What "done" means for this file

The four items above are all that stands between the build and a working pilot. None
of them is code. When an item completes, edit this file: move it from "waiting" to a
date and a one-line pointer to the evidence. A checklist that is never updated is the
same as no checklist.

| # | Item | Status | Evidence when done |
|---|---|---|---|
| 1 | Cloud account + deploy | **Ready, waiting on owner** | `deploy.yml` green, `/health` 200 over TLS 1.3 |
| 2 | 10,000-user load test on staging | **Ready, waiting on owner** | `profile : 10,000` + all PASS in `LOAD_TEST_RESULTS.md` |
| 3 | iOS signed build + TestFlight | **Ready, waiting on owner** | Build installed on a phone, signing in |
| 4 | COMPLIANCE §9 signature | **Ready, waiting on owner** | Three signed rows, status line dated |
| 5 | PUSH-REQUIRED: Firebase credentials | **Required before national rollout** | `POST /notifications/dispatch` shows `configured: true`; a push reaches a phone |
| 6 | Migrations 025 and 027 on the production role | **To do before the pilot** | The access checks and the takeover check in section 6 pass on a production copy |
| 7 | Real-device check on Android, iPhone and Windows | **Ready, waiting on owner** | A dated note per device with a pass or fail for each step in §7 |
| 8 | Native-speaker review of the translations | **Ready, waiting on owner** | Reviewer and date on every row of `docs/TRANSLATION_REVIEW.md` |
| 9 | Scheduling: Redis in production, and the monthly audit purge | **Set up in slice 6; owner to confirm** | `REDIS_URL` set, the start line in the API log (9c), and a dated monthly audit-purge entry in the parish office log (9b) |

# Go-Ye — NDPR / GDPR Compliance Checklist

**Scope:** the Go-Ye app (Android, iOS, Windows), the API and the database.
**Regimes:** Nigeria Data Protection Act 2023 (and the NDPR it replaced), and the
EU GDPR for any data subject in the EU.
**Status as of the Phase 8 close**, last reviewed row by row against the code. Items
marked ✅ are implemented and tested; ⚠️ needs a human decision before the pilot;
⬜ was out of scope for the phase that owned it. **The sign-off table in §9 is still
blank** — nobody has reviewed this document, and a ✅ below is the code's claim, not a
signatory's.

**Rows corrected when this document was checked against the code at the Phase 8 close:**

- §3.4 promised a retention job "in Phase 6" that was never built. Built in slice 6 for the automatic jobs (device-token purge, escalation, dashboard refresh). The 24-month audit purge stays manual by decision (§10, §7.1).
- §5.1 named a **Settings → Privacy screen that does not exist** — the privacy controls
  are a sheet opened from a record; the policy itself is not in the app.
- §6.6 deferred training to Phase 7, which has closed — now a stated gap.
- §4.3 and §4.4 said "Phase 6" in a way that read as *not done*. Phase 6 **did** deliver
  both: TLS 1.3 at the load balancer and `storage_encrypted = true` on RDS. They are
  configured and never `apply`-ed, which is a different sentence from "not implemented".
- §2.4 said "one tap"; it is two taps and a confirmation, and that is deliberate.

Every ✅ below was re-read against the file it cites. Where a claim rests on a test, the
test was opened; where it rests on terraform, the resource was opened.

A compliance checklist that only says ✅ is not trustworthy. Each row names the
artefact that proves it, and a test or endpoint where that is possible.

---

## 1. Lawful basis and consent

| # | Requirement | Where | Status |
|---|---|---|---|
| 1.1 | Consent obtained **before** storing a convert | `POST /converts` DTO (`IsIn([true])`) + DB `CHECK (consent_given = true)` | ✅ |
| 1.2 | Consent wording shown and stored with the record | `CONSENT_TEXT` / `CONSENT_TEXT_VERSION` in `src/privacy/privacy.service.ts`, served at `GET /privacy/consent-text`; `converts.consent_timestamp` | ✅ |
| 1.3 | Consent can be withdrawn, and withdrawal stops processing | `POST /privacy/converts/:id/consent {action:'withdrawn'}` → status `inactive` + pending reminders cancelled. Test: *shows the consent a record was collected under, then its history* | ✅ |
| 1.4 | Proof of consent kept separately from the record | `consent_events` (append-only; wording version per row) | ✅ |
| 1.5 | Member register consent (the person agreed to be a member) | Recorded by the creating worker; `consent_events` accepts `members` too | ⚠️ The paper member form still needs a consent line — Director's decision |
| 1.6 | Children under 18 need guardian consent | Policy in `docs/PRIVACY_POLICY.md` §6 | ⚠️ No field enforces it yet; proposed `guardian_consent` boolean before pilot |

## 2. Individual rights

| # | Requirement | Where | Status |
|---|---|---|---|
| 2.1 | Right of access / portability: export everything about a person | `GET /privacy/:entity/:id/export` — record + consent history + stage history + follow-up tasks and logs + linked member row. Test: *exports everything held about one person* | ✅ |
| 2.2 | Right to rectification | `PATCH /converts/:id`, `PATCH /members/:id`, versioned and audited (D-24) | ✅ |
| 2.3 | Right to erasure | `POST /privacy/:entity/:id/erase` — anonymises in place, clears 9 fields, keeps counts and audit. Test: *erases every identifying field but leaves the counts intact* | ✅ |
| 2.4 | Erasure is one tap for the data subject | App: open the record → the privacy icon (`convert-detail-privacy`, or the same sheet from the member register) → *Remove my data* → confirm. **Two taps and a confirmation, not one**, and the confirmation is deliberate — see the note below | ✅ present, described accurately |
| 2.5 | Erasure is immediate, not queued for approval | The endpoint completes it in the request; `erasure_requests.status = 'completed'` | ✅ |
| 2.6 | You can see what was removed | `erasure_requests.cleared_fields` (JSON array) | ✅ |
| 2.7 | Withdrawal is distinct from erasure | Two separate endpoints, two separate semantics (§1.3 vs 2.3) | ✅ |
| 2.8 | Answering a request within 30 days | Operational commitment, logged in the parish office | ⚠️ Needs a named contact per country (Director) |

**What erasure does and does not do (verified against the code, not the summary).**

`POST /privacy/:entity/:id/erase` clears nine identifying columns on a convert
(`full_name` → the marker, `phone`, `address`, `notes`, `gender`, `age_range`,
`assigned_parish_id`, `assigned_followup_user_id`, `client_uuid`) and sets
`status = 'removed'`; it clears the free-text `followup_logs.notes` and cancels open
tasks with their outcomes. The e2e test reads the row back with real SQL and asserts
each field — that claim holds.

Two limits a reader should know, neither of which is a defect in the erasure itself:

1. **The row still exists, on purpose.** Counts, stage history and the audit trail must
   survive a removal or the Directorate's reports become false the moment someone
   exercises a right. That is the design, and the marker makes it legible.
2. **A removed record is no longer listed** (fixed — D-73). It used to be: the list
   filtered by scope, stage and search only, so a `status = 'removed'` row still appeared
   in `/converts` and could be opened, showing the marker instead of a name. Dashboards
   were always right, because every stat filters `status = 'active'`
   (`stats.service.ts`, `004_stats.sql`), so only the list was wrong. That made it a
   *containment* gap, not a disclosure one — no name, phone or address was shown — but a
   worker who removed a record and still saw it in their list would reasonably think the
   removal had failed, and might remove it again or escalate.

   `GET /converts` now defaults to `active` and `inactive`, and takes `?status=removed`
   for an audit that needs to find the marker row. `inactive` stays visible on purpose:
   that is what a withdrawn consent looks like, and a pastor who cannot see a withdrawal
   cannot honour it. The total is filtered by the same expression as the page, so the
   count cannot contradict the rows beneath it.

## 3. Storage limitation and retention

| # | Requirement | Where | Status |
|---|---|---|---|
| 3.1 | Retention periods defined per table, in writing | `retention_policy` table + `docs/PRIVACY_POLICY.md` §3 | ✅ |
| 3.2 | Retention periods are reviewable as data | `GET /privacy/retention` | ✅ |
| 3.3 | A retention run is predictable before it deletes | `GET /privacy/retention/candidates` (counts only) | ✅ |
| 3.4 | Retention is executed on a schedule | **Scheduled, with one exception.** Automatic (slice 6, `apps/api/src/jobs/`): the device-token purge, daily 02:15 Africa/Lagos; the follow-up escalation, hourly; the dashboard refresh, daily. Each is idempotent, logs one line of counts, and alerts Sentry on repeated failure. **Manual on purpose:** the 24-month purge of `convert_audit` and `member_audit` (`purge_audit_older_than(730)`), because §7.1 and §10 require a person to confirm it. It is listed with who confirms it and how often in `docs/OWNER_ACTIONS.md` §9b. Tested: a real Postgres and real Redis suite (`scheduled-jobs.e2e-spec.ts`) runs the jobs without any HTTP request, checks that two runs and two instances never send twice, that a failing run is retried, and the daily jobs on a simulated clock | ✅ for the automatic jobs; the audit purge stays manual by decision |
| 3.5 | No data kept "just in case" | Each table's `rationale` states its purpose | ✅ |
| 3.6 | Push tokens (`device_tokens`) are kept only while the phone is in use | `retention_policy` row `device_tokens`: 60 days. `device_tokens_purge_stale()` (migration 027) removes rows whose `last_seen` is older than that. It runs **daily from the scheduler** (02:15 Africa/Lagos, `device_token_purge`), and at the start of each dispatch. Each sign-in refreshes `last_seen`. A token the push service reports as unregistered is deleted at once, during the every-minute dispatch. A takeover writes `audit_logs` `device_token.takeover` (from user, to user, time; never the token value). Tested on a simulated clock: the purge removes only rows past the window, and a second run removes nothing | ✅ tested and scheduled. Not counted in `GET /privacy/retention/candidates`, because row-level security shows the caller only their own tokens |

## 4. Security of processing (art. 32)

| # | Requirement | Where | Status |
|---|---|---|---|
| 4.1 | Access control by hierarchy, enforced in the database | PostgreSQL RLS on every table; `path <@` rule; the hierarchy suite tries cross-unit access as each role | ✅ |
| 4.2 | Two independent implementations of the access rule | API guard + RLS (never only the UI) | ✅ |
| 4.3 | Encryption in transit | **Delivered in Phase 6.** `infra/terraform/main.tf` terminates TLS 1.3 at the load balancer (`ssl_policy = ELBSecurityPolicy-TLS13-1-2-2021-06` on `aws_lb_listener.https`), with an ACM certificate | ✅ **in the infrastructure, not yet `apply`-ed** — `terraform apply` has never run (no AWS account). Dev and CI run plain HTTP. The claim is that the configuration is correct and reviewed, not that it is live |
| 4.4 | Encryption at rest | **Delivered in Phase 6.** `storage_encrypted = true` on the RDS instance (`main.tf`, gp3); SSM parameters are `SecureString` under a KMS key | ✅ same caveat as 4.3: configured, never `apply`-ed |
| 4.5 | Encrypted local store on device | `LocalStore` interface ready; SQLCipher swap is D-18 | ⚠️ **Known gap** — see A-20. The store holds cache and queue data only, wiped at sign-out |
| 4.6 | No personal data in logs | Only hashes and counts are logged; `message_usage` stores a recipient hash, never the number. Tests assert the usage report contains no phone number | ✅ |
| 4.7 | Tokens are hashed at rest | `refresh_tokens.token_hash`, `otp_codes.code_hash` (SHA-256 + pepper) | ✅ |
| 4.8 | Account lockout and rate limiting | OTP request/verify/login/refresh throttles; OTP attempt counter (`OTP_MAX_ATTEMPTS`) | ✅ |
| 4.9 | Audit of who viewed or changed personal data | `audit_logs` + `consent_events` + `sync_conflicts` + `erasure_requests` | ✅ (viewing audit: see 4.10) |
| 4.10 | Read-access audit for personal data | Not implemented — writes and consent are audited, reads are not | ⚠️ Deliberate: logging every read is itself a personal-data store. Proposal in `docs/SECURITY.md` §5 |
| 4.11 | Password storage | bcrypt (10 rounds) for admin accounts | ✅ |
| 4.12 | Secrets not in code | `.env.example` documents every variable; CI has no production secret | ✅ |

## 5. Transparency

| # | Requirement | Where | Status |
|---|---|---|---|
| 5.1 | Privacy policy published and reachable in the app | `docs/PRIVACY_POLICY.md` is published as a document. **In the app there is no Settings screen and no policy screen** — `PrivacySheet` (`features/privacy/privacy_sheet.dart`) opens from a convert's detail (`convert-detail-privacy`) and from the member register, and it offers export / withdraw / erase, not the policy text | ⚠️ **Corrected.** Controls reachable ✅; the *policy* is not readable in the app. Either a screen is built or the policy is shipped alongside the app — a Director decision, since it affects what "published" means |
| 5.2 | The policy matches the code | The closing section of the policy lists the endpoints that enforce it, and those endpoints exist (verified against `privacy.controller.ts`) | ✅ for what it claims — it does not claim the app renders it |
| 5.3 | The wording the person agreed to is the wording stored | `consent_events.text_version`; `GET /privacy/consent-text` returns the same version | ✅ |
| 5.4 | Native-language policy | EN/Yoruba/Hausa/Igbo/French/Pidgin | ⚠️ English only; translation review tracked in `docs/TRANSLATION_REVIEW.md` |

## 6. Accountability and governance

| # | Requirement | Where | Status |
|---|---|---|---|
| 6.1 | Records of processing activities | This document + `docs/ARCHITECTURE.md` data model | ✅ |
| 6.2 | A named data protection contact | `privacy@rccg.example` placeholder | ⚠️ **Director must supply the real address before pilot** |
| 6.3 | Data processing agreement with the builder (Infoflex) | Contractual | ⚠️ Director/legal |
| 6.4 | Sub-processors listed | SMS (Termii/Twilio), WhatsApp (Meta), push (Google FCM), email (SMTP), hosting | ⚠️ Deploy-time; the app is fully functional with all providers mocked |
| 6.5 | Breach notification within 72 hours | Procedure below | ⚠️ Needs the Director's contact tree |
| 6.6 | Staff training on handling personal data | `docs/training/HELPDESK.md` and `TRAIN_THE_TRAINER.md` cover the handling questions workers will actually ask; the guides do not contain a dedicated data-protection module | ⚠️ Partial. Phase 7 has closed, so this is no longer "later" — a data-protection module is missing from the pack |
| 6.7 | Data protection impact assessment | This checklist plus `docs/SECURITY.md` | ⚠️ Sign-off before pilot |

## 7. Operating procedures

### 7.1 Monthly retention run (human-confirmed)

1. Take a database backup and record its id.
2. As Admin, call `GET /privacy/retention/candidates` and compare with last month.
3. If the counts look right, run the retention SQL for the tables that are due
   (the statements live beside `CANDIDATE_SQL` in `privacy.service.ts`).
4. Record the run in the parish office log: date, tables, row counts, backup id.

Step 3 is **not automated for the audit tables** (`convert_audit`, `member_audit`), because those purges need a person to confirm them. The device-token purge is automated (§3.6) as a tested job that alerts on repeated failure (slice 6). Any new table moved into the automatic run needs the same: a tested job, an alert, and a row here.

### 7.2 Data-subject request (any right)

1. The worker opens the person's record → **Privacy**.
2. Access or portability: *Export my data*, then hand over the JSON (or print it).
3. Erasure: *Remove my data*, confirm, and read back what was cleared.
4. Note the date and the request in the parish office log. The API has already
   written the audit row; the log is for the 30-day clock.
5. If the person is not in the local unit's scope, escalate to the unit above —
   never ask the person to tell a worker their data twice.

### 7.3 Breach

1. Contain: revoke the leaking account (`PATCH /users/:id` deactivate) and rotate
   **both** `JWT_SECRET` and `TOKEN_PEPPER`.
   - `JWT_SECRET` signs the access token, which lives fifteen minutes. Rotating it
     stops the token in flight and nothing more — a client holding a valid refresh
     token is back in seconds.
   - `TOKEN_PEPPER` is the HMAC key that refresh-token and OTP hashes are stored
     under, so rotating **it** is what ends a session. It also invalidates
     outstanding login codes, which is what you want during containment.
   - Rotate them together. Rotating only the first gives an attacker one more
     refresh cycle per rotation, which is the opposite of this step's intent.
2. Confirm the pepper is not the development default (`goye-dev-pepper`). A known
   pepper makes "rotate the pepper" meaningless and lets a database dump be turned
   into working OTP codes offline; the API now refuses to start in production with
   it (D-69).
3. Assess: use `audit_logs` + `consent_events` to establish which records and how
   many people.
4. Notify: the Directorate's data protection contact within 72 hours of becoming
   aware; NDPC if the breach is likely to result in risk to data subjects.
5. Record: what happened, what was contained, what changed. Add it to this file.

## 8. What is deliberately **not** in Phase 4

| Item | Why | Where it lands |
|---|---|---|
| Encryption at rest / TLS configuration | Infrastructure, not application code | Phase 6 (Deployment) |
| Automated retention job | Needs a scheduler and alerting to be safe | Phase 6 |
| SMS/WhatsApp data-processing agreements | Commercial | Director + legal |
| Staff training | People, not software | Phase 7 |

## 9. Sign-off

### 9.1 What this sign-off covers

Signing below attests to **three different things**, and they do not all rest on the
same evidence. Naming which is which is the point of this section:

1. **The technical controls are as described.** Evidence: 42 requirement rows in §1–§7,
   each naming the file, endpoint or test that proves it. **28 rows are ✅** and were
   re-read against the code at the Phase 8 close — and two of those 28 (4.3, 4.4) are
   ✅ *conditionally*: the configuration exists and is reviewed, but `terraform apply`
   has never run, so neither is live yet.
2. **The open items are accepted for the pilot.** There are **14 ⚠️ rows**, and they are
   listed in §9.2 below with the person who must close each. A signature accepts them
   as known and bounded; it does not make them go away.
3. **The legal wording is approved.** This is the part no engineer can do — the privacy
   notice at `docs/PRIVACY_POLICY.md`, the consent text at
   `GET /privacy/consent-text`, the breach procedure in §7. Approving it is a legal act.

### 9.2 The 14 open items, and who closes each

A signature that does not say what it is signing over is decoration. These are the
exceptions.

| # | Item | Owner | Blocks pilot? |
|---|---|---|---|
| 1.5 | Paper member form needs a consent line | Director | Yes |
| 1.6 | No `guardian_consent` field for under-18s | Infoflex lead (code) | Yes, if under-18s are enrolled |
| 2.8 | Named data-protection contact per country | Director | Yes |
| 3.4 | Retention job not built — nothing deletes candidates | Infoflex lead | Closed for the automatic jobs in slice 6. Open only for the 24-month audit purge, which stays manual by decision (§10) |
| 4.5 | Local cache/queue not encrypted (A-20) | Infoflex lead | No — cache only, wiped at sign-out |
| 4.10 | No audit log of *reads* (deliberate) | Infoflex lead | No — proposal in `docs/SECURITY.md` §5 |
| 5.1 | Privacy policy is not readable inside the app | Director decides | Yes — decide screen or shipped document |
| 5.4 | Policy is English only | Director / translation review | No |
| 6.2 | Real postal address for the policy | Director | Yes |
| 6.3 | DPA wording with SMS/WhatsApp providers | Director + legal | Yes |
| 6.4 | Providers still mocked | Owner (accounts + keys) | No — app works mocked; real SMS needs it |
| 6.5 | Incident contact tree | Director | Yes |
| 6.6 | Data-protection training module missing from the pack | Director | No |
| 6.7 | This sign-off | All three | Yes — it is this table |
| 10.1 | `audit_logs` access log kept at 7 years (§10, 9.5); 24-month rule covers only the edit trail | Data-protection officer | No — decide before the audit trail is reviewed |

**8 of the 14 block a pilot.** Separately, the two conditional ✅ rows (4.3 TLS, 4.4
encryption at rest) become real the moment `terraform apply` runs — until then traffic
is plain HTTP in dev and CI, which is item 1 of `docs/OWNER_ACTIONS.md`.

### 9.3 Signature

Signing attests to the three things in §9.1, having read §9.2 and accepting the open
items listed against your role as known and bounded.

| Role | Name (print) | Signature | Date |
|---|---|---|---|
| Director, RCCG Evangelism Directorate | ______________________________ | ______________________ | __________ |
| Data protection contact | ______________________________ | ______________________ | __________ |
| Infoflex lead | ______________________________ | ______________________ | __________ |

**Status: UNSIGNED as of 2026-12-10.** No row above has been reviewed by a human. The
✅ symbols in §1–§7 are the code's claims, re-checked against the code by the build
team — they are not a signatory's assertion, and §9.1 point 3 is not something a build
team can sign at all.

The checklist item that tracks this is item 4 in `docs/OWNER_ACTIONS.md`.

### 9.4 What must happen before this table is signed

1. Read §1–§8. Each row names its evidence; spot-check three.
2. Settle §9.2 rows 5.1 (privacy policy in-app or shipped), 6.2 (address) and 1.5
   (member form) — these are decisions, not work.
3. Legal review of `docs/PRIVACY_POLICY.md` and the consent wording.
4. Sign, scan, and attach to the Directorate's records. Update the date in this file
   and change the status line above.

If any of §9.2's blocking items is **not** accepted for the pilot, the pilot does not
start. That is the correct outcome: a compliance document whose exceptions are
implicit is worse than none, because it looks like assurance.

## 10. Audit trail: who can read it, masking, and retention (slice 2)

Scope: the edit and reassignment trail for converts (`convert_audit`) and the edit trail for members (`member_audit`). This is separate from the access log `audit_logs` (see §9.5).

| # | Requirement | Where | Status |
|---|---|---|---|
| 9.1 | Only Admin reads the audit trail | RLS `convert_audit_select` / `member_audit_select` = `app_is_admin()`; API `@Roles('ADMIN')` on `GET /converts/:id/audit` and `GET /members/:id/audit`. A leader or worker who edited a record cannot read its trail | ✅ tested (`reassign.e2e-spec.ts`, section 4) |
| 9.2 | Phone numbers in audit responses show only the last 3 digits | `maskAuditValues` / `maskPhone` (`apps/api/src/common/mask.ts`) applied to `before_values` and `after_values`. The raw number is never in the response body | ✅ tested |
| 9.3 | Audit rows cannot be changed by the app | No UPDATE policy; the app role holds SELECT and INSERT only (DELETE only for Admin, below) | ✅ tested (`leader-edit.e2e-spec.ts`) |
| 9.4 | Audit retention is **24 months** | `retention_policy` rows `convert_audit` and `member_audit` with `retain_days = 730`; counted by `GET /privacy/retention/candidates`; purged by `purge_audit_older_than(730)`, which only Admin can run | ✅ tested (purge keeps recent rows, removes rows older than 24 months, refused to a leader) |
| 9.5 | The older access log `audit_logs` (who opened a record) | Unchanged: Admin-only read (already enforced), **7-year** retention from migration 015. This document does not shorten it without a decision | ⚠️ **Open decision for the Director.** The 24-month rule in 9.4 covers the edit and reassignment trail only. Shortening `audit_logs` to 24 months would be a separate change |

**How the purge runs.** It is **not scheduled**, on purpose. It stays the monthly, human-confirmed run in §7.1 (`docs/OWNER_ACTIONS.md` §9b lists who confirms it and how often): an Admin checks the candidate counts for `convert_audit` and `member_audit`, then runs `SELECT purge_audit_older_than(730)` and records the run (date, row count, backup id) in the parish office log.

**Reassignment notifications.** Reassignment writes an in-app notification (`GET /notifications`, rows in `notifications`) in every case. Push goes through the same messaging door as SMS (`MessagingService`, monthly quota applies), using the existing `device_tokens` table. The push status is on the row (`push_status`: pending, sent or failed). With no real push provider, nothing is sent and nothing is marked sent. The in-app row is the pilot channel. Real push needs the Firebase credentials in `docs/OWNER_ACTIONS.md` §5, which is required before national rollout.

**Open item for the Director (audit retention).** `audit_logs`, the access log (§9.5), keeps **7 years** under migration 015. The slice-2 decision is to leave it at 7 years until the data-protection officer decides. Do not shorten it silently: a change needs the officer's sign-off and a migration.


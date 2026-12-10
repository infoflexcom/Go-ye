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

- §3.4 promised a retention job "in Phase 6" that was never built — now a stated gap.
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
| 3.4 | Retention is executed on a schedule | **Nothing is scheduled.** The only implementation is the manual monthly run in §7.1, driven by `GET /privacy/retention/candidates`; there is no cron job, no BullMQ worker and no `@Cron` anywhere in `apps/api` | ⚠️ **Not built, and no longer promised.** Phase 6 closed without it, so it is a gap rather than a deferral. Candidates are counted in nine tables (`CANDIDATE_SQL`, `privacy.service.ts`); nothing deletes them |
| 3.5 | No data kept "just in case" | Each table's `rationale` states its purpose | ✅ |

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

Never automate step 3 until Phase 6 has a tested job and an alert on failure.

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

| Role | Name | Date |
|---|---|---|
| Director, RCCG Evangelism Directorate | | |
| Data protection contact | | |
| Infoflex lead | | |

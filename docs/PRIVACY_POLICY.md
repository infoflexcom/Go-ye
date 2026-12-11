# Go-Ye — Privacy Policy

**Applies to:** the Go-Ye app (Android, iPhone, Windows) and the Go-Ye portal.
**Controller:** RCCG Evangelism Directorate. **Processor / builder:** Infoflex.
**Last updated:** 2026-12-07 · **Consent text version:** `2026-12-v1`

**Where this text actually appears.** The consent wording a person is asked to agree
to is served by the API at `GET /privacy/consent-text` and is versioned
(`2026-12-v1`), so the app, the portal and this document cannot drift apart. That
endpoint is the authority for consent.

**Two corrections, made during the Phase 8 audit:**

- This page is **not** shown in a "Settings → Privacy" screen. There is no Settings
  screen in the app, and no screen renders this policy. The privacy *controls* —
  export, withdraw consent, remove my data — open from a record: a convert's detail
  (the privacy icon, `convert-detail-privacy`) or the member register.
- So this document is published **alongside** the app, not **inside** it. Read
  `COMPLIANCE.md` §5.1, which now says the same thing. Whether that satisfies
  "published and reachable" is a Director decision, not a code one.

---

## 1. What we collect, and why

| Data | Why we hold it | Lawful basis |
|---|---|---|
| Name, phone, address, gender, age range | To follow up a person who made a decision for Christ, and to route them to the nearest parish | Consent (explicit, recorded before storage) |
| Decision date, stage (New Convert → Planted), follow-up notes | To run the follow-up ladder (Day 1 call, Day 3 pray, Day 7 visit) | Consent; legitimate interest of the church in completing the follow-up it started |
| Member register fields (email, date of birth, marital status, department, date joined) | The church's own membership record, for pastoral care and reporting | Consent; legitimate interest |
| Consent events (what you agreed to, when, and the wording) | To prove consent was given, and to honour withdrawal | Legal obligation (accountability) |
| Audit log (who viewed or changed a record) | To detect misuse of personal data and answer your questions | Legal obligation |
| Device push token | To deliver the reminders you or your parish asked for | Consent |

We do **not** collect location, contacts, photos, or advertising identifiers. The
app has no advertising, no analytics SDK and no crash reporter that sends personal
data.

## 2. Who can see your record

Access is by church unit, not by individual whim. A worker sees the records of
their own unit and the units beneath it — never a neighbouring parish, never a
level above. A Parish Pastor Admin sees one parish. An Area Leader sees the area's
own converts plus every parish under it. This rule is enforced twice: by the API
and by the database itself (PostgreSQL row-level security), so a bug in a screen
cannot widen it.

One named follow-up worker per person is assigned; they are the person who will
call you.

## 3. How long we keep it

The retention policy is published as data (`GET /privacy/retention`) so it can be
checked, not just believed:

| Record | Kept | Then |
|---|---|---|
| Convert record (active) | While follow-up is ongoing | — |
| Convert record (closed/removed) | 7 years | Anonymised |
| Member record (inactive) | 7 years after leaving | Anonymised |
| Follow-up notes | 2 years | Deleted |
| Tract view analytics | 1 year | Deleted |
| Login codes (OTP) | 24 hours | Deleted |
| Audit log | 7 years | Deleted |

A monthly retention run is reviewed by a human before anything is removed; see
`docs/COMPLIANCE.md`.

## 4. Your rights, and how to use them in the app

| Right | Where | What happens |
|---|---|---|
| See what we hold about you | Any record → **Privacy** → *Export my data* | A JSON document with your record, consent history, follow-up tasks and notes is produced immediately |
| Correct a mistake | Any record → **Edit** | Your worker can correct it; the change is versioned and audited |
| Withdraw consent | Record → **Privacy** → *Withdraw consent* | Contact stops immediately: the record leaves the active list and pending reminders are cancelled. The record stays for 7 years, then is anonymised |
| Remove my data | Record → **Privacy** → *Remove my data* | Every identifying field (name, phone, address, notes, gender, age) is cleared at once, the consent is recorded as withdrawn, and an audit row of what was cleared is kept. The record survives without identifying you, so the church's totals stay accurate |
| Complain | The parish office, then the RCCG Directorate | A complaint is logged and answered within 30 days |

"Remove my data" is a **one-tap** action for the person asking, and it takes effect
immediately — there is no approval queue. It cannot be undone; the app asks for
confirmation with your name shown.

## 5. Where the data lives

Your data is stored in the church's database on servers controlled by the
Directorate. Data is encrypted in transit (TLS). Personal data is not written to
application logs or crash reports: logs record the fact of an action, never a
phone number or a name.

Local copies: the app keeps a copy of the records visible to you on the device, so
that a New Decision can be recorded without a signal. That copy is wiped on sign
out. (Device-level encryption of that copy is tracked as decision D-18: the store
is inside the OS sandbox today and is scheduled to move to SQLCipher.)

## 6. Children

The app is for adult soul-winners and church workers. A convert under 18 may be
recorded only with the consent of a parent or guardian, given to the worker and
noted in the record.

## 7. Contact

RCCG Evangelism Directorate — data protection contact: `privacy@rccg.example`
(replaced with the Directorate's real address before pilot; tracked in
`docs/COMPLIANCE.md`).

---

### For developers: what this document obliges the code to do

1. `POST /converts` refuses a record without `consentGiven: true` (database check
   as well as DTO).
2. Consent is stored with a timestamp and a text version; every later event is
   appended to `consent_events` and never edited.
3. `GET /privacy/:entity/:id/export` returns the person's whole record, including
   derived rows (stage history, follow-up tasks and logs).
4. `POST /privacy/:entity/:id/erase` clears exactly the fields listed in
   `PII_FIELDS` and writes an `erasure_requests` row naming them.
5. No endpoint logs a name, phone number, address or message body.
6. The retention table and policy are data, and the candidate counts are
   read-only.

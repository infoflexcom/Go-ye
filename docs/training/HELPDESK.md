# Helpdesk and WhatsApp support runbook

Phase 7.5. This is the document the person holding the support phone reads. It
answers the same five questions the app's Help & Support screen answers, in the
same order, and then says what to do when the answer is not enough.

The in-app screen (`lib/features/help/help_content.dart`) and this file must not
disagree. If you change one, change the other — a test in
`test/help_tour_test.dart` guards the keys, not the prose, so the prose is a
human's job.

---

## 0. Before the first call: set up the line

The app does not fetch a helpdesk number from a server. It is compiled in, so
that the *no network* screen can tell somebody who to call while they have no
network — a number fetched over the network would be unavailable in exactly the
case it is needed. Two build-time values:

```
flutter build apk --release \
  --dart-define=GOYE_HELPDESK_WHATSAPP=2348012345678 \
  --dart-define=GOYE_HELPDESK_PHONE=+2348012345678
```

* `GOYE_HELPDESK_WHATSAPP` — digits only, country code first, **no** `+` and no
  spaces. The app strips anything else, but keep the source clean.
* `GOYE_HELPDESK_PHONE` — in international form, because that is what the
  dialler needs.

If neither is set the Help & Support screen still works: the five answers show,
and the WhatsApp and Call buttons are hidden rather than dead. Check that before
shipping a build to a diocese (`HelpdeskContact.isConfigured`).

**Who is behind the line.** One named person per country, plus a backup, and a
published rota. A number that rings out is worse than no number.

---

## 1. The five questions

### "I cannot log in."

**First, establish which of the three it is** — they sound identical on the
phone:

| What they say | What it usually is | What to do |
|---|---|---|
| "I never get the code" | the number is not the one registered, or they asked for five codes in a minute and the rate limit is holding them | have them check the number against what the parish office has, with the `+234` or leading `0`; wait a minute; tap *Send code* **once** |
| "The code is wrong" | an old code — the previous one stays valid for its full life and the newest is not necessarily the one they read | use the most recent SMS, and read it digit by digit back |
| "It says the number is not registered" | they are at the wrong parish, or the office has not added them | the parish office can see whether the number is registered. **You cannot add a user** — that is the parish's job on the Admin screen |

**What you must not do:** log in for them, or read them a code from a log. If
somebody needs to be in and cannot be, that is an escalation (see §3), not a
favour.

### "It is not working — there is no network."

This one is usually *not* a fault. Say plainly:

> "Keep going. Anything you add is saved on the phone and sends itself when the
> network comes back. You do not have to type it again."

Then read the badge at the top of their screen — it is always visible, precisely
so a field worker knows whether what they just saved has reached the server:

* **"Offline"** — nothing is queued; everything they entered has already gone;
* **"Offline · 3 to sync"** — three records are queued and safe on the phone. Ask
  them to leave the app installed and open it once where there is signal;
* **"3 to sync" on its own** — they have signal and the queue is draining. It
  says "Syncing" while it works; if it stays at the same number for more than a
  few minutes, that is the escalated case, not something to talk them through.

Records only leave the phone if the app is **uninstalled or the phone is wiped**,
so tell them not to uninstall "to fix it". That is the one genuinely destructive
action here.

### "It says this person is already there" (duplicate convert)

A duplicate-phone warning **does not block saving**, on purpose — families really
do share a number. So:

1. If both records are the same person: open the second one, delete it. Only the
   person who entered it, or their parish pastor, can.
2. If they are different people sharing a phone (a household): leave both. Add
   the distinct name in the name field so the follow-up worker can tell them
   apart; do not force a fake number.
3. If a *leader above the parish* is the one asking, they cannot delete a
   parish's record from above — see §2.

### "This convert is under the wrong parish."

Only an **area leader or above** can move a record between parishes, and they do
it, not the person who spotted it. That is deliberate: it is what stops one
parish quietly moving another's data.

Take: the convert's full name, the phone number, the parish it is under now, and
the parish it should be under. Pass it to the area leader. Record the request and
the date.

### "Delete this person's data."

This is a data-protection request and it has a deadline, not just a procedure.
"Remove my data" on the convert record:

* erases name, phone and address **immediately**;
* asks for a reason and records on the audit trail that it was done.

Tell the person it is done the same day. Do not queue it. If the request comes to
*you* rather than through the app, still get it done through the app, so the audit
trail shows a church complying with a request — that trail is the evidence.

If the person is not the one asking (a relative, a pastor), get the request in
writing before doing it, and never delete by phone call alone.

---

## 2. What support may and may not do

| May | May not |
|---|---|
| Explain any screen, in the caller's language | Log in as the caller |
| Ask the parish office to check a registration | Add a user or a unit |
| Take a wrong-parish request and pass it to the area leader | Move a record themselves |
| Walk somebody through "Remove my data" | Delete a record on their behalf without their words in writing |
| Reset a demo tenant | Touch production data to "make it work" |

Anything in the right column is a change to somebody's church records. The person
whose record it is, or their own level of leadership, does it.

---

## 3. Escalation path

```
Caller
  └─ Helpdesk (this document, WhatsApp line)
       ├─ answer in §1?  → resolve, log, done
       └─ not in §1
            ├─ data or access problem in one parish
            │     → Parish pastor / admin           (same day)
            ├─ record under the wrong unit, or disputed
            │     → Area leader                     (2 working days)
            ├─ a user sees numbers that look wrong
            │     → check the definition first (§4); if still wrong,
            │       → area leader, then zone leader (5 working days)
            └─ the app itself is broken, a screen crashes, data did not save
                  → engineering (see below)          (acknowledge same day)
```

**Reaching engineering.** Open an issue with: the platform (Android/Windows/iOS),
the app version — **shown at the bottom of the Help screen** (`/help`, the version
line under the buttons; there is no Settings → About screen) — what was tapped, what
was expected, what
happened, and — if a record did not save — whether the "waiting" badge was
showing. Never paste a convert's name, phone number or address into an issue.
A screenshot is fine **only** if it shows no personal data; blur it otherwise.

---

## 4. "The numbers look wrong" — check this before escalating

Nine times in ten the dashboard is right and the expectation is not:

* **Total vs direct.** A leader's own converts are *direct*; *total* is their
  unit and everything below it. A parish pastor's direct and total are equal, so
  a country leader seeing "2 direct, 126 total" is not a bug — it is the same
  rule at a bigger size.
* **Members are not converts.** A planted convert who has been promoted shows in
  members, and stays in the convert history; the count that goes *down* is
  "active converts", not "converts ever".
* **Today's list is pending only.** A completed task disappears from it. A
  worker who says "my list is empty" may simply have finished.
* **Yesterday's converts are not in today's totals until the roll-up runs** —
  which is immediate in normal use and deferred during a bulk import (the
  seeder's `--bulk` path turns deferral on and refreshes once at the end).

If, after all four, the number is still wrong, it is an engineering issue and the
date and the two numbers you saw are the useful part of the report.

---

## 5. Response-time targets

These are commitments to the diocese, not aspirations:

| Situation | First reply | Resolved |
|---|---|---|
| Cannot log in during a service or a soul-winning outing | **30 minutes** | same day |
| Data did not save / "waiting" badge stuck | **2 hours** | same day |
| A data-deletion request | **immediately** | **same day** |
| Wrong-parish or disputed record | 1 working day | 2 working days |
| Numbers look wrong | 1 working day | 5 working days |
| App crashes, cannot be used | 2 hours (acknowledge) | depends on release |

Outside those, the line is best-effort. A soul-winning outing on a Saturday
morning is the busiest hour of the week; the rota must cover it.

---

## 6. What to write down

Every call gets five lines, because the pattern across calls is the product's
next fix:

```
date · caller's role · what they said in one line ·
what it turned out to be (one of §1/§4, or "new") ·
what was done
```

Review them monthly with the engineering owner. When three calls in a month are
the same "new" thing, it belongs in the app, not in this runbook.

# Train-the-trainer pack

Phase 7.4. For the people who will teach Go-Ye in their own diocese: a two-day course
outline, the exercises to run on the demo tenant, and the answers — because a trainer
who cannot predict what the screen will show cannot teach it.

Everything here runs on the demo accounts ([`DEMO_ENVIRONMENT.md`](DEMO_ENVIRONMENT.md),
password `DemoTrain2026`). Reset before day one:

```
npx tsx src/db/scripts/demo-tenant.ts --reset
```

---

## What a trainer must be able to do before teaching

Not "have seen the app". Be able to do these five, without notes, on a phone:

1. Add a convert with the network off, and explain the badge.
2. Mark a follow-up task done **with an outcome note**, and explain why the note is
   compulsory.
3. Predict, before opening it, whether a country leader's direct and total differ.
4. Explain why a parish cannot move a convert to another parish.
5. Say what to do when somebody asks to be deleted, and why it is not "delete it
   later".

If any of those five is shaky, the course will pass that shakiness on twenty times.

---

## Day 1 — the app (6 hours including breaks)

| # | Minutes | Slide | Content | Exercise |
|---|---|---|---|---|
| 1 | 15 | 1–3 | Why: the parish that loses track of a convert | none — tell one true story |
| 2 | 20 | 4–6 | The three lists: Converts, Members, Today. Why they are separate | **E1** |
| 3 | 45 | 7–14 | The New Decision form, field by field, including consent | **E2**, **E3** |
| 4 | 20 | 15 | Break | |
| 5 | 40 | 16–20 | Offline: the queue and the badge | **E4** |
| 6 | 40 | 21–26 | Today and the outcome note | **E5** |
| 7 | 30 | 27–29 | What the numbers mean (direct vs total) | **E6** |
| 8 | 25 | 30–32 | Help & Support, and the helpdesk line | **E7** |
| 9 | 20 | 33 | Close: the five things a trainer must be able to do | |

### Slide outline

**1. Title.** Go-Ye — training the trainers.
**2. One true story.** A convert who was not followed up. (The trainer supplies it;
it must be real.)
**3. What this course is.** Not a manual. Five things you will be able to do.
**4. Three lists.** Converts = people just reached. Members = people here. Today = who
needs you now. *Why separate: they answer three different questions, and merging them
loses the one that matters most — who is new.*
**5. Converts.** The list, the search, the + button. Every level can register.
**6. Members.** The list, the + button, and the promotion path.
**7. The New Decision form.** One screen, ten fields, sixty seconds.
**8. Name.** Ask how they write it.
**9. Phone and WhatsApp.** A wrong digit is a person nobody visits.
**10. Address.** Street and area. Also the first thing erased on a deletion request.
**11. Language.** So the messages are readable.
**12. Unit.** Pre-filled. Wrong unit = wrong leader's dashboard.
**13. Consent.** Required. What it protects, and who it protects.
**14. Save.** The sheet closes at once. That is the offline design, not a bug.
**15. Break.**
**16. Offline first.** Why the app stores on the phone: the street has the worst
signal.
**17. The queue.** What "2 to sync" means.
**18. The badge.** Offline / N to sync / Syncing. Always visible.
**19. Replay after a crash.** The record has an idempotency key, so it cannot double.
**20. The one destructive action.** Uninstall or wipe before sending.
**21. Today.** Pending only, overdue first.
**22. The call.** Phone, address, days since contact.
**23. Done needs a note.** Why the app refuses a bare tick.
**24. A note that helps.** "Prayed with her, coming Sunday" vs "done".
**25. Leaving one open.** And telling the parish pastor.
**26. What Today is not.** It is not the member list and not a to-do for the parish.
**27. Direct vs total.** The one distinction leaders get wrong first.
**28. The four dashboard numbers.** Contacted within 24h, completion, neglected,
baptised/planted.
**29. Acting on one number.** Read for two minutes, act once.
**30. Help & Support.** Where it is on a phone and on a computer.
**31. The five questions it answers.** Including with no network.
**32. The helpdesk line.** WhatsApp and call; the number is built in.
**33. Close.** The five abilities from the top of this document.

---

## Day 2 — leading and data (5 hours)

| # | Minutes | Topic | Exercise |
|---|---|---|---|
| 1 | 30 | Reading a leader's dashboard; drilling down three taps | **E8** |
| 2 | 30 | What a leader may and may not do | **E9** |
| 3 | 40 | Onboarding a parish, using [`ONBOARDING_CHECKLIST.md`](ONBOARDING_CHECKLIST.md) | walk the checklist |
| 4 | 30 | The helpdesk's five questions, from [`HELPDESK.md`](HELPDESK.md) | **E10** |
| 5 | 40 | Data protection: consent, deletion, and the audit trail | **E11** |
| 6 | 40 | Running the course: the 90-minute parish session | rehearsed in pairs |
| 7 | 30 | Common mistakes, from real support calls | **E12** |

---

## The exercises

Each exercise says what to do, what the screen should show, and **why the answer is
the answer** — the last part is what makes a trainer rather than a user.

### E1 — Name the three lists (5 min)

Ask the room, before any screen is opened: what is the difference between a convert, a
member, and somebody on Today?

**Answer:** a convert is a person reached who is not yet settled; a member is somebody
already in the church; Today is work, not a category of person. One person can be all
three at different times. The lists are separate because "who is new" is the question
the church most often loses the answer to.

### E2 — Add one convert, correctly (10 min)

Sign in as `soulwinner@goye.test`. Add a convert with an invented name and a number
like `+2348000000000`.

**Should show:** the sheet closes immediately; the badge counts one.

### E3 — Add one convert with a problem (10 min)

Deliberately leave the consent box unticked and press Save.

**Should show:** the app refuses, with a message about consent. **Why:** consent is a
hard gate in the app and in the database, not a suggestion. A trainer who has seen it
refuse can answer "is this really required?" without hesitating.

### E4 — The offline drill (15 min)

Turn mobile data off. Add a convert. Watch the badge. Turn data on. Watch it clear.

**Should show:** "Offline · 1 to sync", then "Syncing", then clear. **Why:** this is
the single most valuable exercise in the course. A field worker who trusts the badge
stops re-entering records, and re-entering is where duplicates come from.

### E5 — Today, with a real note (10 min)

Sign in as `followup@goye.test`. Open Today, complete one task.

**Should show:** the app refuses a bare tick; the note saves and the task leaves the
list. **Why:** the note is the handover. A tick with no note tells the next worker
nothing, and the next worker is usually a different person.

### E6 — Predict the numbers (10 min)

Before opening anything, ask the room to write down: `country.leader@goye.test`'s
direct and total converts.

**Answer:** 2 direct, 126 total. Then check on screen. **Why:** the gap between the
two is the whole idea of a hierarchy, and it is the number that gets misquoted upward
if nobody is taught it. (Admin has 4 direct and 252 total; a parish pastor has 2 and 2 — direct and total
the same, because nothing sits underneath a parish.)

### E7 — Find Help & Support twice (5 min)

On a phone: it is under **More**. On a computer: in the sidebar. Open it in both.

**Should show:** the same five questions. **Why:** a trainer is the first line of
support, and must know where the second line is.

### E8 — Drill down from a country to a parish (10 min)

Sign in as `country.leader@goye.test`. Open **Units**, pick the lowest completion, go
down twice.

**Should show:** a parish dashboard. **Why:** three taps is the whole job of a leader
on this app. If it takes ten, they will not do it.

### E9 — What a leader may not do (10 min)

As the country leader, try to move a convert to a different parish, or delete one
belonging to a parish.

**Should show:** it cannot be done from above. **Why:** it is a deliberate protection.
A parish's records belong to the parish; a leader asking for a change makes a request,
and equality before the data is the point.

### E10 — Answer a helpdesk call (10 min)

In pairs: one reads a case from [`HELPDESK.md`](HELPDESK.md) §1, the other answers
using the runbook only.

**Why:** the runbook is only useful if it can be used under pressure. If an answer is
not in it, that is a defect in the runbook, and the pair should say so.

### E11 — A deletion request (10 min)

Walk through "Remove my data" on a demo convert. Note what it asks for and what it
leaves.

**Should show:** name, phone and address erased; a reason asked; an entry on the audit
trail. **Why:** this is the church's evidence that it acted when asked. Doing it "next
week" is the failure.

### E12 — The duplicate trap (10 min)

Add the same person twice, deliberately, with the same phone number.

**Should show:** a duplicate warning that **does not block saving** — because families
share numbers. **Why:** the correct response is to check, not to panic; and the fix is
deleting the *second* record, not merging two people into one.

---

## Running the parish session (90 minutes)

That is [`ONBOARDING_CHECKLIST.md`](ONBOARDING_CHECKLIST.md) steps 8–14. Rehearse it
in pairs on day 2, one as trainer and one as a parish pastor who has never seen a
smartphone. The complaints are the curriculum.

---

## Materials to bring

* Printed [`QUICK_START_CARDS.md`](QUICK_START_CARDS.md), one set per role in the room.
* Printed [`ONBOARDING_CHECKLIST.md`](ONBOARDING_CHECKLIST.md), one per parish.
* The nine guides from [`guides/`](guides/), for whoever asks for something to take
  away.
* A way to show the phone screen on a projector — for a room, a phone held up is not
  enough.
* The demo tenant reset, and `--list` output pasted into the course chat.

**Do not bring a production login "so it looks real".** The demo tenant has the same
shape and the same rules, and a real login in a training room is a breach waiting for
somebody to take a photograph of the screen.

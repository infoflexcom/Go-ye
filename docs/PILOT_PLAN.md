# Go-Ye — Phase 5 Pilot Plan

**Status:** execution plan. Nothing here has been run yet; this document is what
Phase 5 hands to the people who will run it.
**Owner:** Infoflex (build) with RCCG pilot leadership (field).
**Version under test:** `v0.4` — see `PROGRESS.md` for the tag and the gate record.

---

## 1. What the pilot is for

Not to show that the app works. That is what Phases 1–5 proved, on 304 API tests,
a layout suite over nine roles and three screen sizes, a 1M-row load test and a
2 GB emulator profile.

The pilot answers four questions that no test can:

1. **Does a soul-winner on a real phone, in a real outreach, record a convert in
   under 60 seconds?** (US-WINNER-03.) The unit test proves the form can be filled
   in that time; only a person holding a phone in a crowd proves it.
2. **Are converts actually contacted within 24 hours?** (US-CONVERT-02.) This is
   the app's whole reason for existing, and it depends on whether leaders act on
   the tasks, not on whether the scheduler fires.
3. **Is anything lost?** Offline sync is tested; a Sunday with no signal in a
   hall with 400 people is the real test.
4. **Do the leaders' totals match what they know to be true?** If the Area Leader's
   number does not match the Parish Pastor's count of decisions, the app has a
   credibility problem that no dashboard can recover from.

Everything below exists to answer those four, and nothing below is worth doing if
it does not.

---

## 2. The five parishes

Five parishes across **two kinds of location** — a city and a semi-urban area —
because a parish with reliable 4G and a parish with 2G on a good day are different
products.

Fill this table with real units before the pilot starts. The names here are the
structure to copy; **the org units must already exist in the app** (Admin › Units),
with their leaders registered and their `path` correct — a pilot on a half-built
hierarchy measures the hierarchy, not the app.

| # | Parish | Type | Zone | Area | Parish Pastor Admin | Soul-winners | Follow-up workers | Phone(s) in use |
|---|---|---|---|---|---|---|---|---|
| P1 | _[city parish]_ | city | _[zone]_ | _[area]_ | _[name, phone]_ | _[n]_ | _[n]_ | _[Android version]_ |
| P2 | _[city parish]_ | city | _[zone]_ | _[area]_ | _[name, phone]_ | _[n]_ | _[n]_ | _[Android version]_ |
| P3 | _[semi-urban parish]_ | semi-urban | _[zone]_ | _[area]_ | _[name, phone]_ | _[n]_ | _[n]_ | _[Android version]_ |
| P4 | _[semi-urban parish]_ | semi-urban | _[zone]_ | _[area]_ | _[name, phone]_ | _[n]_ | _[n]_ | _[Android version]_ |
| P5 | _[semi-urban parish]_ | semi-urban | _[zone]_ | _[area]_ | _[name, phone]_ | _[n]_ | _[n]_ | _[Android version]_ |

**One Zone Leader and one Area Leader must be named and active.** The drill-down is
the feature the hierarchy was built for, and it needs a real chain to prove: the
Area Leader's total must reconcile with the sum of their parishes (down to the
`isSelf` row — see the 5.1 finding), and the Zone Leader must be able to see
across their Areas.

**Target: 30–100 users total.** Below 30 the sample is too small to distinguish "the
feature is unused" from "nobody was in the field that week"; above 100 the daily
triage in §6 stops being possible with the team available. A realistic split:

| Role | Per parish | Total (5 parishes) |
|---|---|---|
| Parish Pastor Admin | 1 | 5 |
| Soul-winner | 4–12 | 20–60 |
| Follow-up worker | 1–3 | 5–15 |
| Area Leaders (shared across the parishes above them) | — | 2–4 |
| Zone Leader | — | 1 |
| **Total** | | **33–85** |

---

## 3. Run it alongside one real outreach

The pilot is not a demo session. It runs **alongside one actual outreach** chosen by
the pilot leadership — a church planting drive, a crusade follow-up, a parish
evangelism Sunday — so that every number in the app corresponds to a person who was
actually spoken to.

**Before the outreach (the week before):**

- [ ] Org units exist and are correct (Admin › Units), with the Area/Zone chain.
- [ ] Every pilot user is registered, with the right role and the right unit.
- [ ] Each phone has the pilot APK installed and has **signed in once on Wi-Fi**
      (first sign-in needs a connection; `docs/INSTALL_ANDROID.md`).
- [ ] Each phone has opened the dashboard at least once, so the session is cached.
- [ ] Leaders have been walked through the drill-down **once**, in person.
- [ ] Consent wording has been read out to the soul-winners (`docs/COMPLIANCE.md`).
      They must be able to say why consent is asked, not just tap the box.

**During the outreach:**

- Soul-winners record each decision in the app, on the phone, as it happens —
  not from memory afterwards. A record written from memory at 9 pm is a record of
  what someone remembered, and the 60-second target is about the live case.
- Follow-up workers work from the task list, and mark **done + outcome** — not
  just done. An outcome-less task is a task that will be chased again.
- At least two phones must be in an area with no signal for part of the day. If
  every phone has 4G the offline path is untested in the only place it matters.

**After the outreach (within 24 hours):**

- Every phone: confirm the pending badge is **0**.
- Leaders: compare the app's count with their own count. Write down any difference
  — the size of the difference is a finding, not an embarrassment.

---

## 4. What is measured, and how

Four success criteria, each with a source that is not "someone said so".

### 4.1 Convert registration under 60 seconds

**Measure:** for each soul-winner, time from tapping **New Decision** to the record
appearing in the list, over their first five conversions during the outreach.

**How:** the app records `created_at` on the server, so the wall-clock time of the
record is known. The start time is the hard part, so use the simplest honest method:
the pilot coordinator observes five conversions per soul-winner with a stopwatch,
and the app's own list is used to confirm the record landed.

**Pass:** median under 60 s, and the 90th percentile under 90 s. A median under 60 s
with a 90th percentile of four minutes means the form breaks on some field — most
likely a phone number format — and that is the finding worth having.

**The number to watch:** how many conversions are *abandoned* part-way. If a
soul-winner starts the form and does not finish, the 60-second target is a fiction
no matter what the median says. Ask them; there is no telemetry for this.

### 4.2 Converts contacted within 24 hours

**Measure:** the dashboard's `% contacted within 24h`, per parish, compared against
the follow-up task list.

**How:** the app computes it from task completion timestamps. Cross-check one
parish by hand: pick ten converts and confirm each was actually called. If the
dashboard says 80% and the hand-check says 50%, the metric is measuring taps, not
calls — which is a finding about the metric and belongs in the report.

**Pass:** the dashboard figure and the hand-checked figure agree within 10
percentage points, and the figure itself is reported (not gated — the pilot's job is
to discover the baseline, and a low number discovered honestly is more useful than a
high number gamed).

### 4.3 No data loss

**Measure:** records created on a device = records on the server, for every device,
at the end of the pilot.

**How:** the pending badge is the device's own claim; the server is the truth. For
each device, compare the app's record count with the API's count for that user
(`AuditService` records every create with the acting user). Any difference is a
**failed criterion**, not a caveat.

**How to catch the interesting failure:** at least once during the pilot, put a
phone in airplane mode, record three converts, force-stop the app, and turn the
network back on. All three must appear. This is the exact scenario the queue exists
for, and it is cheap to run.

### 4.4 Leaders' totals match

**Measure:** a Parish Pastor's total = the sum of their direct converts and their
parishes' converts; an Area Leader's total = the sum of their Areas' parishes plus
their own.

**How:** the Area Leader and one Parish Pastor each export the same period
(PDF/Excel/CSV) and compare by hand, on paper, in the same room. The reconciliation
bug found in 5.1 (a drill-down showed 14 where the roll-up said 13, fixed by the
`isSelf` row) is exactly the class of defect this criterion exists to catch, and it
is invisible without a human comparing two pieces of paper.

**Pass:** every total reconciles on the first attempt, for every parish, at the end
of the pilot.

### 4.5 Crash-free sessions ≥ 99.5%

**This figure is `undefined` until it is computed, and the build cannot compute it
by itself.** Sentry's own crash-free percentage comes from its SDK's session
lifecycle; the app does not use the Sentry SDK (D-43), so it sends crashes, not
sessions. The number is therefore assembled from three sources:

| Source | What it counts | Where it comes from |
|---|---|---|
| Uncaught Dart errors | fatal app-level exceptions | Sentry, event tag `install_id` |
| Distinct installs | the denominator | `crash_install_id` per device, reported with every event and with each launch |
| Native crashes | Java/Kotlin process deaths | Play Console → Android vitals (the `.aab` goes to internal testing, so this is populated) |

```
crash-free sessions = 1 − (sessions with an uncaught error or native crash)
                          ÷ (distinct installs × sessions per install)
```

Sessions per install are taken as **launches**, counted on the device and sent with
the crash report — the same counter Sentry would use. The formula is written here so
that the number in the pilot report can be checked, not taken on faith.

**Pass:** ≥ 99.5%. **And:** every crash found is fixed, or is recorded in the pilot
report with a reason it was not fixed. A 99.6% with an unfixed crash in the list is a
worse outcome than 99.4% with every one closed.

---

## 5. Feedback

Every pilot user gets the form in `docs/PILOT_FEEDBACK_TEMPLATE.md`. Two
requirements:

- **It is filled in on the device or on paper, in the user's own words**, not
  paraphrased by the coordinator. The value is in the phrasing: "it is not
  remembering my name" is a different bug from "sign-in is slow".
- **The Parish Pastor Admin fills in the leader section**, which asks the totals
  question and the drill-down question. A pastor who cannot find the number they
  need is the most important finding the pilot can produce.

Soul-winners who are not comfortable writing get a five-minute interview with the
coordinator, recorded on the same form.

---

## 6. Daily bug triage

**Every day during the outreach week, 30 minutes, the same time.** Attend: the
build owner, one field coordinator. Not a committee.

The routine, in this order:

1. **Read yesterday's crash and error reports** (Sentry, both projects). Anything
   new is triaged now — the phase's own rule is that crashes found are fixed.
2. **Read the pending badges.** A device whose queue has been non-empty for more
   than 24 hours is a bug in the connection, the queue or the server, and one of
   the three must be named before the meeting ends.
3. **Read the day's feedback forms.** Anything that repeats is a defect; anything
   that appears once is a note.
4. **Assign.** Each item gets one owner and one of: *fix today*, *fix this week*,
   *record and defer with a reason*. Nothing is left unassigned — an unassigned
   finding is how a pilot produces a report nobody acted on.

**Escalation:** a data-loss report or a crash that stops a soul-winner recording is
fixed the same day or the phone is switched back to paper for that parish until it
is. Losing a convert's record is worse than losing a day of app usage.

---

## 7. Release mechanics

`docs/INSTALL_ANDROID.md` is the hand-over guide. The things the team must have
ready before the first install:

| Item | Where | Note |
|---|---|---|
| `GoYe-<version>-pilot.apk` | CI artifact from `android-release.yml` | verified: not debug-signed, has ARM code, carries a DSN |
| `GoYe-<version>.aab` | same workflow | for Play internal testing |
| `SHA256SUMS.txt` | same artifact | send with the APK; a truncated file is the most common install failure |
| Signing keystore | **not in the repository** | ⚠️ back it up in two places outside GitHub. Its loss cannot be undone: the app can never be updated under the same Play listing again. Record the two locations here: ______________________ |
| `GOYE_SENTRY_DSN` | repository secret | a pilot build without it fails the release workflow on purpose |
| API URL | repository variable `GOYE_API_URL` | set to the deployed pilot API, not localhost |

**iOS:** there is no macOS runner on this account, so there is no TestFlight build
for this pilot. `ios.yml` documents exactly what must be enabled. The pilot runs on
Android and Windows; the pilot report must say so rather than implying iOS was
tested.

**Windows:** `GoYe-Setup-<version>.exe` and the portable bundle come from
`windows.yml`; `docs/INSTALL_WINDOWS.md` is the hand-over guide. A 1366x768 laptop
is a supported pilot device (Phase 5.4).

---

## 8. Timeline

| Day | What happens |
|---|---|
| −7 | Org units, users, roles confirmed in the app; phones prepared and signed in |
| −3 | Coordinator walks each parish through the app once, in person |
| −1 | Final check: every phone opens, every dashboard loads, badge is 0 |
| 0 | **Outreach.** Records created live, at least two phones offline for part of it |
| +1 | Queue check on every phone; leaders compare totals |
| +2 … +6 | Follow-up week: tasks worked, 24-hour rate measured, forms collected daily |
| +7 | Hand-reconciled totals; exports compared on paper |
| +8 … +9 | Analysis; the pilot report (`docs/PILOT_REPORT_TEMPLATE.md`) written |
| +10 | **Decision gate** (§9) |

---

## 9. The decision gate

The pilot ends with one question, answered in writing, in the pilot report:

> **Pilot feedback satisfactory?**
> **YES** → proceed to Phase 6.
> **NO** → return to Phase 3 and refine modules.

"Unsatisfactory" means any of the four criteria in §4 failed without a recorded
reason, or the feedback forms show a problem that stops a leader using the app for
the job they were given. It is a legitimate outcome: the point of a pilot is to find
this out before 5,000 parishes do.

---

## 10. Known limitations the pilot must not be blamed for

These are recorded so that a finding is not mistaken for a surprise:

- **The 10,000-concurrent-user claim is an extrapolation.** A-25: the load test
  proved 2 s p95 at 100 virtual users. Re-run `apps/api/src/scripts/load-test.ts`
  against the deployed instance before the pilot starts; if it does not reproduce,
  that is the first finding.
- **iOS is not built.** No macOS runner.
- **Minification is off**, so the artifacts are larger than they could be (5.4), and
  crash traces are readable — which is the trade the pilot needs.
- **Crash-free is computed from three sources** (§4.5), not one vendor dashboard.
- **The app has no session envelopes**, so Sentry's own percentage will read
  unhelpfully. Ignore it; use §4.5.

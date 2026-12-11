# Go-Ye — Pilot Report

**Replace every `_[…]` with a fact. A report with an unfilled blank is not finished.**

| | |
|---|---|
| Pilot version | `v0.4` (`GoYe-0.4.0-pilot.apk`, sha256 `____________________`) |
| Dates | outreach ______, follow-up ______ to ______ |
| Parishes | 5 (§2 of `docs/PILOT_PLAN.md`) |
| Users | ______ soul-winners, ______ follow-up workers, ______ Parish Pastors, ______ Area/Zone Leaders |
| Report author | ______ |
| Signed off by | ______ (build), ______ (field) |

---

## 1. The four questions, answered

Copy the evidence, not just the verdict. A "pass" with no number is not evidence.

| Criterion | Target | Measured | Verdict |
|---|---|---|---|
| Convert registration | median < 60 s, p90 < 90 s | median ____ s, p90 ____ s, ______ abandoned mid-form | ☐ pass ☐ fail |
| Contacted within 24 h | reported; hand-check agrees within 10 points | dashboard ____ %, hand-check ____ % | ☐ pass ☐ fail |
| No data loss | every device: created = stored | ____ devices, ____ records created, ____ stored, ____ mismatch | ☐ pass ☐ fail |
| Leaders' totals match | all reconcile on first attempt | ____ of ____ reconciled | ☐ pass ☐ fail |
| Crash-free sessions | ≥ 99.5% | ____ % (§4.5 formula, from ____ events / ____ installs) | ☐ pass ☐ fail |

---

## 2. Crash-free sessions, worked out

Show the arithmetic, because the number is assembled from three sources and cannot
be taken from a vendor dashboard (see `docs/PILOT_PLAN.md` §4.5).

```
distinct installs                     = ____
launches (sum across installs)        = ____
uncaught Dart errors (Sentry)         = ____
native crashes (Play vitals)          = ____
sessions affected                     = ____

crash-free = 1 − (sessions affected ÷ launches) = 1 − (____ ÷ ____) = ____ %
```

If `launches` is not available for some devices, say so and compute on the devices
that reported it — an honest partial number beats a fabricated complete one.

---

## 3. Crashes and defects found

Every row gets a status. "Deferred" needs a reason, not a shrug.

| # | What happened | Severity | Devices | Status | Fix / reason deferred |
|---|---|---|---|---|---|
| 1 | | ☐ blocker ☐ major ☐ minor | | ☐ fixed ☐ deferred | |
| 2 | | | | | |

**Blockers left open at the end of the pilot: ____.** If this is not 0, the decision
gate in §6 cannot be YES and the reason must be written below.

---

## 4. What the feedback forms said

Read all forms, then count. Do not lead with the most articulate complaint.

**Most common annoyance (n = ____):**

> 

**Something that was said once and matters** (a single report of a name on the wrong
screen outranks ten reports of "colour is dull"):

> 

**Did anyone go back to paper?** ____ people. Why:

> 

**Language:**

> 

**Would they use it again?** ____ yes, ____ not sure, ____ no.

---

## 5. What surprised us

This section is the pilot's real output. List anything that contradicts a
documented assumption in `docs/ASSUMPTIONS.md` or a decision in `docs/DECISIONS.md`,
and say which one.

| Finding | Contradicts | Consequence |
|---|---|---|
| | A-__ / D-__ | |

**The 10,000-user extrapolation (A-25):** re-ran the load test against the deployed
pilot instance — ☐ yes, result ______ ☐ no, and the claim stays an extrapolation.

---

## 6. DECISION GATE

The pilot ends here. Answer in writing; the answer is a decision, not a summary.

> ### Pilot feedback satisfactory?
>
> Consider the four criteria in §1, the blockers in §3, and the forms in §4.
> "Satisfactory" means: every criterion either passed or failed for a recorded
> reason that does not block a leader doing their job.
>
> **YES → proceed to Phase 6.**
>
> **NO → return to Phase 3 and refine modules.**

| | |
|---|---|
| **Answer** | ☐ **YES — proceed to Phase 6**  ☐ **NO — return to Phase 3** |
| Overdue or unfixed items carried into the next phase | |
| Who decided | |
| Date | |
| If NO: which modules return to Phase 3, and what "refined" means for each | |

---

## 7. Sign-off

| | Name | Date |
|---|---|---|
| Build owner (Infoflex) | | |
| Field lead (RCCG pilot) | | |
| Data protection contact (consent, NDPR — see `docs/COMPLIANCE.md`) | | |

**Pilot closed:** ☐ yes ☐ no — if no, state what is still running and when it will
close.

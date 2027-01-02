# KPI Definitions

Every figure the KPI dashboard and its exports show, defined once, here. Where the
code and this document disagree, one of them is a defect: the definitions below
are the ones the automated probe in `apps/api/test/kpi-probe/` measures against a
real PostgreSQL on every run.

**Who sees it.** `GET /kpis/report` and `GET /kpis/report/export` are reachable
by every signed-in user, but the scope is decided by the caller, never by a
query parameter they can widen. Admin gets the Directorate shapes below.
Everyone else gets `scope: 'unit'` — their own org unit and everything below
it — and a `?countryId=` from them is ignored. An account attached to no unit
and not Admin is refused (403): it has no unit to report on. The underlying
queries also run under the requester's RLS context like every other read.

**Scope.**

| Caller | `scope` | Covers |
|---|---|---|
| Admin, no `countryId` | `global` | Every country root and below |
| Admin, `?countryId=` | `country` | That country and below |
| Any other signed-in user | `unit` | Their own unit (returned as `unitId`/`unitName`/`unitLevel`) and below |

Regions are always grouped under their country, so a region can never appear
twice or under the wrong country. A unit report below country level lists no
countries at all — its totals are the unit's, and a country row would be a
wider scope than the one requested. Cached `total_converts`/`total_members`
are read from the scope root's row only: those columns already roll up the
subtree, so summing them over every descendant would count each person once
per ancestor.

---

## The period

| Parameter | Meaning | Example |
|---|---|---|
| `quarter` | A calendar quarter | `2026-Q1` or `2026q1` |
| `year` | 1 January to 31 December | `2026` |
| `from` + `to` | An explicit window, both required | `2026-01-01&to=2026-03-31` |

Periods are **inclusive of both ends**, and are refused rather than guessed: a
missing parameter, an unparseable quarter, a two-digit year, or a window that
runs backwards all return `400`. A report that silently substitutes a default
period looks correct while being about the wrong months, which is the worst
failure mode available to it.

Dates are ISO `YYYY-MM-DD`. The label the report prints (`2026 Q1`, `2026`) is
carried into the export so a forwarded file states its own period.

---

## The figures

Each definition names the table it reads. The denominator matters as much as the
numerator and is stated in every case.

### Decisions recorded

Active converts whose `decision_date` falls in the period.

- **Source:** `converts` (`decision_date`, `status = 'active'`)
- **Why "active":** a record later removed or corrected should not keep counting
  toward a quarter that has closed.

### Tracts shared / tracts opened

Tracts shared in the period, and how many of those shares were opened.

- **Source:** `tract_shares` (`created_at`, `opens`)
- **Opened** is the sum of `opens` on shares *created* in the period — not opens
  that happened during the period on older shares. A share created in March and
  opened in April counts in March, because that is when the work was done.

### Contacted within 24 hours (%)

Of the converts who decided in the period, the share contacted within a day.

- **Contact** means either a `followup_logs` row for that convert, or a
  `kind = 'call'` follow-up task marked `done`.
- **The window is the decision day plus the day after.** Only a *date* is stored
  for the decision, never a time, so an exact 24-hour window would really mean
  "the same calendar day" and would call someone contacted at 9 a.m. the next
  morning uncontacted. The day-after window is the honest reading of the rule
  when the moment of decision is unknown.
- Measured on the probe fixture, the stricter same-day rule reports 15% where
  this rule reports 38% — a difference of three people out of thirteen.

### Follow-up completion rate (%) — **the one target**

Of the follow-up tasks **due** in the period, the share marked `done`.

- **Source:** `followup_tasks` (`due_at`, `status`)
- **Target: 60% or more**, stated in the Master Spec (Module C).
- The report states `met` or `not met` explicitly rather than printing 71 next to
  60 and leaving the comparison to the reader.
- Tasks due in the period and still pending count against the rate. Tasks due
  next quarter do not, however early they were completed.

### Baptised within 6 months (%) / Planted in Parish within 6 months (%)

Of the converts who decided in the period, the share reaching that stage **within
six months of deciding**.

- **Source:** `stage_history` (`to_stage`, `created_at`) against `converts.decision_date`
- **Deliberately not bounded by the period.** A decision on 28 March has until
  28 September to reach Baptised. Bounding the stage change to the quarter would
  undercount every late-quarter convert by construction — the probe caught this
  exact bug reporting 0% when the true figure was 15%.
- Only the *first* transition to the stage counts; a convert moved back and
  forward again does not count twice.

### Neglected converts

Active converts in scope who decided more than seven days ago and have neither a
follow-up log nor a completed task.

- **Source:** `converts`, `followup_logs`, `followup_tasks`
- A **count**, not a rate. This is a worklist for a supervisor, and "12 people"
  is more actionable than "4.7%".

### Active soul-winners

Distinct users who shared a tract or completed a follow-up task in the period.

- **Source:** `tract_shares.shared_by_user_id`, `followup_tasks.assigned_user_id`
- A measure of who is *doing* the work, not of who holds the role.

### Parishes onboarded / parishes total

Parishes that registered a convert themselves in the period, against the number
of active parishes **in the report's scope**.

- **Source:** `org_units` (`level = 'parish'`, `is_active`), `converts.owner_org_unit_id`
- "Onboarded" means the parish registered somebody **itself**. A convert
  registered by an area leader and later assigned to a parish is the area's work,
  not evidence the parish has started using the app — counting it would flatter
  the number.

### Total converts / total members

The roll-up for the whole scope, per country and per region.

- **Source:** `unit_stats` — the same cache the per-unit dashboard reads.
- Reading the same cache is deliberate: it makes the report and the screen agree
  by construction rather than by coincidence, and it is why the two cannot drift.
- Country and region rows are the cache's rolled-up totals, not sums computed
  here, so a unit whose figures are stale shows the same stale figure in both
  places instead of two different numbers.

---

## Figures with no target

Only follow-up completion has a target from the brief. The rest are reported with
`target: null` and `met: null`, and each carries a `basis` sentence explaining
what it means. Inventing a target — "we should baptise 30% within six months" —
would make the report about its author rather than about the work, and would turn
a measurement into a judgement nobody asked for.

If the Directorate sets targets later, they belong in one place (the `targets`
object in `apps/api/src/kpis/kpis.service.ts`) so a target can be added without
touching a query.

---

## Exports

`GET /kpis/report/export?format=csv|xlsx` returns the same numbers as the screen,
with `#` header lines stating the period, the window, the scope and generation
time, and the target beside its actual. A unit report with no country rows
carries a `(unit total)` row instead of an empty table. The `.xlsx` is SpreadsheetML 2003 per
[DECISIONS.md](DECISIONS.md) D-20, matching the existing dashboard export.

A file leaves the app and gets forwarded, so it carries its own context: period,
scope, and target-versus-actual. A spreadsheet of numbers with no period in it is
a question waiting to be asked six months later.

Names are quoted on the way out. A parish called `St. John's, Ikeja` must not
become two columns.

---

## How these definitions are checked

`apps/api/src/kpis/kpis.service.spec.ts` tests the decisions — period parsing,
target verdicts, region-to-country assembly, escaping — with no database.

`apps/api/test/kpi-probe/` runs the **actual statements** (extracted from the
service, so there is one copy) against a real PostgreSQL holding a fixture whose
every figure is derived by hand in `seed.sql`'s comments. Run it with:

```bash
cd apps/api
DATABASE_URL=postgresql://... python3 test/kpi-probe/run.py
```

It exits 77 and skips when `DATABASE_URL` is unset, so it never silently passes
without a database.

The probe was written because PostgreSQL here lacks the `ltree` extension; it
shims `ltree` with `text` plus the one operator these queries use, so the
statements run unmodified. What it does not prove — PostgreSQL's native `ltree`
semantics, and RLS narrowing for a non-Admin caller — is covered by the hierarchy
suite in CI. This limitation is recorded rather than papered over.

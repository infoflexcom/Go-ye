# Phase 3 — Core Modules: manual verification

**This document exists late.** Phases 1, 2 and 4–8 each close with a `phase-N-demo.md`;
Phase 3 did not, and `PROGRESS.md` does not say why — the file was never created, not
deleted (no commit in the repository's history touches this path). The Phase 3 exit gate
record in `PROGRESS.md` was therefore the only record that the phase shipped, and the
standing rule in `docs/MASTER_SPEC.md` was not met.

It is written now from the code as it stands, **not** from memory of the phase. Every
route below is a constant in `lib/router/app_router.dart`, and every widget key is a
`static const Key` declared on the screen that owns it. Nothing here names a screen that
does not exist — if you cannot find the route or the key, that is a defect in this
document, not a step you skipped.

All paths are relative to `apps/mobile_desktop/`.

---

## 1. Which screens this phase added

| Task | Route constant | Path | Screen |
|---|---|---|---|
| 3.0 | `GoYeRoutes.dashboardPath` | `/dashboard` | `features/dashboard/dashboard_screen.dart` |
| 3.1 | `GoYeRoutes.unitsPath` | `/units` | `features/units/units_screen.dart` |
| 3.2 | `GoYeRoutes.convertsPath` | `/converts` | `features/converts/converts_screen.dart` |
| 3.3 | `GoYeRoutes.membersPath` | `/members` | `features/members/members_screen.dart` |
| 3.4 | `GoYeRoutes.dashboardPath` | `/dashboard` | same screen as 3.0, plus `features/dashboard/drilldown_screen.dart` |
| 3.5 | `GoYeRoutes.followupPath` | `/followup` | `features/followup/followup_screen.dart` |
| 3.6 | `GoYeRoutes.tractsPath` | `/tracts` | `features/tracts/tracts_screen.dart` |

Screens added in later phases — `/admin/messages`, `/feedback`, `/feature-requests`,
`/admin/feedback`, `/admin/kpi`, `/tour`, `/help` — are **not** part of this phase and
will not appear on a Phase 3 build.

## 2. Before you start

You need a signed-in account, and one that can *see something*. The demo tenant from
`docs/DEMO_ENVIRONMENT.md` exists in the tree but was introduced in Phase 7; to verify
Phase 3 as it was delivered, use the seeded database instead:

```
cd apps/api
npm run db:migrate && npm run db:seed
```

The seed creates 126 units and 255 users; sign in as Admin (`admin@goye.test`) or as any
unit leader. Two accounts matter for the visibility check in §3: an Admin, and a
parish-level user.

## 3. The one rule, checked by hand

Phase 3 is where the hierarchy rule stops being a database policy and becomes something a
user can see. Master Spec, one-line rule: *a user sees all records whose unit path equals
or descends from their own unit's path; never siblings or parents.*

1. Open **`/converts`** as the parish user. Note the number of rows.
2. Open **`/converts`** as Admin. The count must be larger, and the parish's converts must
   all be inside it.
3. Open **`/units`** as the parish user. The tree shows **only** that parish — no parent,
   no siblings. Keys: `units-tree` (the tree), `units-add` (create the level beneath you).
4. Back as Admin, open **`/dashboard`** and use `dashboard-drill` to walk down one level.
   The numbers at each level must add up to the level above. `test/dashboard_test.dart`
   asserts the same thing without a human.

**If step 3 shows a sibling parish, stop.** That is the defect the whole phase is built to
prevent, and the hierarchy suite (`apps/api/test/hierarchy/`) should have caught it first.

## 4. Module B — a convert, end to end (3.2)

1. `/converts` → `converts-add`.
2. Fill `convert-form-name`, `convert-form-phone`, `convert-form-address`. Choose the
   owning unit with `convert-form-unit` — **every level can add its own converts**, so the
   picker is not restricted to parishes.
3. **Try to save without ticking `convert-form-consent`.** The form must refuse. Consent
   before storage is a Master Spec requirement, not a nicety.
4. Tick consent, save with `convert-form-save`.
5. Open the row. `convert-detail-stage` shows the stage, `convert-detail-history` shows the
   stage history. Advance the stage and confirm a new history row appears.
6. `convert-detail-promote` turns a Planted convert into a member in one tap. Use it here
   so §5 has something to find.

**Offline.** With the app running, stop the API. Register another convert. The row must be
accepted into the local queue rather than failing. Restart the API; the row syncs. Code
paths: `lib/data/sync_queue.dart`, tested by `test/offline_sync_test.dart` and
`test/sync_queue_test.dart`. A queued write flushes when the app next runs, not on a clock. (The API's background jobs, added in slice 6, do not touch the client outbox.)

## 5. Member register (3.3)

1. `/members` → `members-add`. Add a member at a unit you can see.
2. Import: the register accepts pasted CSV. Paste a row with a phone number that already
   exists — **a duplicate phone warns, it does not block**. If it blocks, that is a defect.
3. Export: the register exports CSV. It opens a **browser download** — `members_screen.dart`
   says so in the banner keyed to `exportOpensBrowser`. A desktop build writes to
   Downloads; that is the same path, not a second feature.
4. The totals on the screen are *own* and *with-below*. As Admin they must agree with
   `/dashboard`.

## 6. Module C — follow-up (3.5)

1. `/followup`. Tabs: `followup-today`, `followup-overdue`, and the all list.
2. `followup-mine` toggles between your own tasks and the whole unit's.
3. Complete a task with an **outcome note**. An empty note must be refused — a "done" with
   no "what happened" is not a follow-up record.
4. `followup-escalate` runs the escalation pass. Overdue tasks move up to the pastor, then
   the area leader.

**No task ever arrives by itself.** The Day-1 / Day-3 / Day-7 / Week-2 ladder is created
in the same transaction as the convert (`converts.service.ts` → `followup.scheduleForConvert`),
but nothing runs on a clock (D-59). Tasks fall due and wait for a screen. A pilot that
expects a reminder notification will not get one.

## 7. Module A — tracts (3.6)

1. `/tracts` → the library, filtered by language. Five languages are seeded; the Master
   Spec names six (EN, Yoruba, Hausa, Igbo, French, Pidgin) — check what your build shows
   against `lib/common/language.dart` rather than assuming.
2. Admin only: `tracts-new` opens the editor. `tract-form-title`, `tract-form-body`,
   `tract-form-media` — the kind is `text | slides | video`. `tract-form-publish` toggles
   visibility; an unpublished tract must not appear in a non-Admin library.
3. Share a tract. It goes out as a WhatsApp/SMS link carrying a token, and the share is
   recorded in `tract_shares`. The open is recorded in `tract_views` when the link is
   opened.
4. `tracts-analytics` shows shares and opens per channel and per tract.

**What analytics cannot tell you:** an "open" is a link being fetched. A person who
receives the link and never taps it is invisible, and a link-preview fetch can count as an
open. Do not read the open count as "people reached".

## 8. What the automated suite covers

Run from `apps/mobile_desktop/`: `flutter test`. The Phase 3 files are

| File | Tests |
|---|---|
| `test/shell_test.dart` | 11 |
| `test/units_test.dart` | 6 |
| `test/converts_test.dart` | 7 |
| `test/members_test.dart` | 6 |
| `test/dashboard_test.dart` | 9 |
| `test/followup_tracts_test.dart` | 12 |
| `test/offline_sync_test.dart` | 11 |

Counted from the files in the tree, not recalled. There is no Dart SDK in the build
sandbox, so these numbers are a count of test declarations; **CI is the only place they
are executed**. See `PROGRESS.md` § "Phase 3 — Exit Gate record" for the run IDs.

## 9. Known gaps at the end of Phase 3

- **No tag.** Phase 4 took `v0.3`, so the tag list jumps `v0.2` → `v0.3` with Phase 3
  unnamed, and Phase 3 has no `v`-tag of its own. Unlike `v0.5` (D-65), this was never
  recorded as a decision; it is simply missing.
- **PDF export** was not delivered here and still is not (A-29).
- **SQLCipher** on the local store is off (D-18); the offline database is an app-private
  file, not an encrypted one (A-20).
- Text is not in ARB files — the catalogue is `lib/common/language.dart` (D-19).

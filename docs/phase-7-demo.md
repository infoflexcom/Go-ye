# Phase 7 demo — training and adoption

Phase 7 is the phase where the software stops being something that runs and becomes
something a parish can be taught to use. It adds two screens (a first-launch tour and
a Help & Support page), nine printed guides, five video scripts, a trainer's course
and a demo database you can hand to a room of twenty and put back afterwards.

Every command below was run in this repository. Where a number appears, it is what the
command returned. Where something could not run, it says so in the same sentence.

---

## 1. What shipped, by task

| Task | Deliverable | Files |
|---|---|---|
| **7.1** Onboarding tour, contextual help, Help & Support | A per-role tour shown once per user; five help topics; WhatsApp and call buttons that work with no network | `lib/features/help/*`, `lib/data/helpdesk.dart`, `lib/router/app_router.dart` |
| **7.2** Nine user guides (PDF, simple language) | Nine A5 PDFs, generated, each teaching add-a-convert, add-members and read-your-dashboard at that level | `docs/training/guides/*.pdf`, `tools/gen_training_guides.py` |
| **7.3** Video scripts and storyboards | Five scripts of 2:00–2:40, shot by shot, with the five translation slots | `docs/training/VIDEO_SCRIPTS.md` |
| **7.4** Train-the-trainer pack | 33-slide two-day outline, twelve exercises with expected results, a card per role, a new-parish checklist | `docs/training/TRAIN_THE_TRAINER.md`, `QUICK_START_CARDS.md`, `ONBOARDING_CHECKLIST.md` |
| **7.5** Helpdesk runbook | The same five questions the app answers, escalation, response-time targets | `docs/training/HELPDESK.md` |
| **7.6** Demo/training environment | Nine named accounts, known password, resettable, guarded against production | `apps/api/src/db/scripts/demo-tenant.ts`, `docs/training/DEMO_ENVIRONMENT.md` |

---

## 2. The tour appears, once, per person

The role model, as it behaves:

| Role | Tour |
|---|---|
| `ADMIN` | the Admin tour |
| `COUNTRY_LEADER` … `AREA_LEADER` (anything `*_LEADER`) | the leader tour |
| `PARISH_PASTOR_ADMIN` | the parish tour |
| `SOUL_WINNER`, `FOLLOWUP_WORKER` | the worker tour |
| anything else | no tour — straight to the dashboard |

Seen-ness is stored per **user id**, not per device: two leaders share a phone in a
parish office, and the second one should still be taught. It is a route, not an
overlay, so it can be re-opened from Help & Support.

**Three defects were found and fixed while making this true**, all of them by CI
rather than by reading (D-55, D-58):

1. `Tours.leader.role` was `'*_LEADER'` — a pattern no `==` or `split` can match — so
   all five leader levels got **no tour at all**.
2. `GoRouter` ignores a redirect whose target is the location it is already on, so
   `splash → /dashboard → /tour` bounced back to `/dashboard`. The tour never appeared
   in the real app either.
3. The tour and help screens were registered inside the `ShellRoute`, mounting a
   sidebar with no selected destination behind a full-screen takeover.

---

## 3. The demo tenant, built and measured

```
$ npx tsx src/db/scripts/demo-tenant.ts --reset
demo-tenant: target localhost:5433/goye (NODE_ENV=staging)
demo-tenant: --reset will DROP every table in that database.
demo-tenant: seeded 126 units, 255 users, 252 converts, 252 members, 0 tasks
demo-tenant: 9 demo accounts ready, password DemoTrain2026
demo-tenant: 128 follow-up tasks for the parish that the guides use
             (overdue, today, tomorrow and done)
```

Then, signed in against a real `dist` API, reading `GET /dashboards/me`:

| Account | direct converts | total converts | total members |
|---|---|---|---|
| `admin@goye.test` | 4 | **252** | 252 |
| `country.leader@goye.test` | 2 | **126** | 126 |
| `parish.leader@goye.test` | 2 | **2** | 2 |

That table is the product in three rows: Admin sees everything, a country leader sees
half, a parish sees its own. Every exercise in the trainer pack starts by asking the
room to predict it.

Five of the nine accounts were used to sign in and fetch that data. All nine are
created by the same upsert and covered by a test.

**The reset guard, exercised:**

```
$ NODE_ENV=production npx tsx src/db/scripts/demo-tenant.ts --reset
demo-tenant: refusing to reset localhost:5433/goye because NODE_ENV=production.
...
$ echo $?
2
```

**A defect found by using it.** On an unreachable database the script printed
`demo-tenant:` and exited 1, because Node's `AggregateError` has an empty `message`.
It now reports `demo-tenant: ECONNREFUSED (first of 2: connect ECONNREFUSED
::1:5433 ECONNREFUSED)`, and three tests pin it down.

---

## 4. The guides are real PDFs, and a gate reads them

```
$ python3 tools/gen_training_guides.py
wrote docs/training/guides/soul-winner.pdf (9 kB)
... nine files ...
9 guides, content fingerprint 83052d8bb7f5c583
```

```
$ python3 tools/test_training_guides.py
training guides: 9 PDFs, three lessons each, 3 named screens and buttons;
video scripts: 5 videos, 5 languages — OK
```

The gate extracts text from the committed PDFs (ASCII85 then DEFLATE, chained, with no
third-party dependency), requires **"How to add a convert"**, **"How to add members"**
and **"How to read your dashboard"** in every one, and rejects any guide or video
script that tells the reader to tap a screen that does not exist. It was
mutation-tested four ways: a renamed heading, an invented `Users` screen, a deleted
PDF, and a missing language slot — each caught.

That last rule is not hypothetical: the first draft of the quick-start cards **invented
a "Users" screen**. The app has no such screen; accounts are created through
`POST /users`. The card now says so.

**Screenshots are not in the PDFs.** Each guide renders a labelled dashed placeholder
until the picture is captured, and `TAKE_SCREENSHOTS.md` lists the eight shots, the
account to sign in as and what must be visible in each. A printed guide with a hole
says "look at your screen here"; a stale picture teaches a button that has moved.

---

## 5. Gates

Run in this sandbox, on the final tree:

| Gate | Result |
|---|---|
| API `jest` | **179/179**, 13 suites |
| `tsc --noEmit` | clean |
| `eslint src/` | clean |
| `check_i18n.py` | OK — 416 keys × 6 languages |
| `check_dart_symbols.py` | OK — 54 lib + 25 test files |
| `test_check_i18n.py` | OK — 13 lexer cases + the real catalogue |
| `check_dart_client.py` | OK — 77 models, operations consistent |
| `check_store_copy.py` | every field within its limit |
| `check_terraform.py` | structure OK (**not** `terraform validate`) |
| `test_training_guides.py` | OK — 9 PDFs, 5 scripts |
| `gen_training_guides.py --check` | OK — PDFs current at `83052d8bb7f5c583` |

From CI, on `e6e11ac`, every workflow that was dispatched — all seven:

| Workflow | Result |
|---|---|
| API — lint, test, build | ✅ |
| OpenAPI + Dart client (now also runs the i18n lexer test and the training-guides gate) | ✅ |
| Flutter — analyze and test | ✅ |
| Android — debug build | ✅ |
| Windows — release build | ✅ |
| Docker — compose smoke test | ✅ |
| Infra — validate, plan, restore drill | ✅ |

These are CI's results, read from the run list, not this sandbox's.

On the tagged commit itself, **Android — debug build failed once and then passed on a
re-run.** The failure was `429 Too Many Requests` from Maven Central while resolving
Kotlin artefacts — the same external cause as an earlier failure in this phase, and
not a code failure. Nothing was changed to fix it; `gh run rerun --failed` passed.
That distinction matters: a build that fails on a registry rate limit and a build that
fails on our source look identical in a red run, and only one of them is ours.

---

## 6. What this phase does not have, stated plainly

* **No screenshots in the guides.** Listed, specified, not captured. Eight files.
* **No recorded video.** Five scripts with storyboards and timing; recording needs a
  phone, a quiet room and five speakers — one per language. The translation slots are
  deliberately empty rather than machine-filled, because a synthetic voice
  mispronounces every Nigerian name.
* **No Dart SDK here.** Every Phase 7 client file was first compiled by CI, not by
  this sandbox, and the phase's early commits were red because of it. The Flutter job
  is green; that is CI's result, reported as CI's.
* **No iOS.** Documented, not built — there is no macOS and no Apple account.
* **No signed artefacts, no `terraform apply`, no deploy.** Ten credentials remain
  owner-only, listed in `docs/CREDENTIALS_NEEDED.md`.
* **The demo tenant figures above were measured before this sandbox was rebuilt.** The
  database does not survive a reset of the sandbox, so the numbers come from the run
  recorded in section 3 of this document and in `PROGRESS.md`; the script that
  produces them is committed and tested, and `--list` was re-run on the final tree.

---

## 7. Exit criteria

| Criterion | State |
|---|---|
| 7.1 tour + help + Help & Support | ✅ |
| 7.2 nine guides, each with the three lessons | ✅ (without screenshots) |
| 7.3 five video scripts with translation slots | ✅ (scripts, not recordings) |
| 7.4 trainer pack | ✅ |
| 7.5 helpdesk runbook | ✅ |
| 7.6 demo environment | ✅ |
| All seven CI workflows green on the tagged commit | ✅ (`e6e11ac`) |
| `docs/phase-7-demo.md` | this document |
| Tag `v0.7` | on the commit that carries this document |

The phase's own question — "will parishes actually adopt this?" — is not answered by a
repository. What the repository owes is that a trainer can walk into a parish with a
printed guide, a demo database, a course and a phone number to call, and teach it.
That now exists.

DONE

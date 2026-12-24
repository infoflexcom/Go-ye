# Screenshots for the guides — what to capture and where it goes

Phase 7.2. The nine guides in `guides/` are generated from
[`../../tools/gen_training_guides.py`](../../tools/gen_training_guides.py) and each
one renders a labelled **dashed box** where a screenshot belongs. This is the list
for whoever fills those boxes.

**Why a box and not a picture.** A guide with a hole shows the reader "look at your
screen here", which is honest and usable; a guide with a screenshot from an older
build, or worse from an invented screen, teaches a button that has moved. Until the
pictures are captured the hole is the correct state, and
`tools/test_training_guides.py` does not pretend otherwise.

---

## Before you start

1. Run the demo tenant ([`DEMO_ENVIRONMENT.md`](DEMO_ENVIRONMENT.md)), so the data
   in every picture is the data in the course:
   `npx tsx src/db/scripts/demo-tenant.ts --reset`.
2. Sign in as the account named for each shot.
3. Set the phone to **360 dp width** for phone shots and the desktop shell to
   **1024×768** for the wide ones, so the guides match what people hold.
4. **No real personal data.** The demo tenant's names are invented; keep them. If a
   screenshot ever shows a real convert, blur the name and the number — a training
   PDF is a document that gets forwarded.

Save as PNG, named exactly as below, in `docs/training/guides/images/`.

---

## The shots

| File | Account | What must be visible | Goes in |
|---|---|---|---|
| `form-new-convert.png` | `soulwinner@goye.test` | the New Decision sheet, part-filled, with the **consent box** and the pre-filled unit visible | every guide, lesson 1 |
| `sync-badge-offline.png` | `soulwinner@goye.test` | the badge reading **"Offline · 2 to sync"** — data off, two records queued | soul-winner, "Working with no network" |
| `members-list.png` | `parish.leader@goye.test` | the Members list with the **+** button and the search field | every guide, lesson 2 |
| `convert-promote.png` | `parish.leader@goye.test` | an open convert record showing **Promote to member** | parish pastor, "Promoting a convert" |
| `followup-today.png` | `followup@goye.test` | **Today** with an overdue item at the top and a due-today item | follow-up worker |
| `dashboard.png` | `parish.leader@goye.test` | the parish dashboard, every tile visible: total converts, contacted within 24h, follow-up completion, neglected | every guide, lesson 3 |
| `units-drill-down.png` | `country.leader@goye.test` | **Units** with the Nigerian children visible and one showing a low completion rate | the five leader guides |
| `admin-messages.png` | `admin@goye.test` | **Messages** with the spend and the remaining budget visible | admin |

Eight shots cover all nine guides: the guides differ in words, not screens.

---

## After capturing

1. Put the files in `docs/training/guides/images/` with those names.
2. Change the placeholder call for the matching lesson in the generator to draw the
   image — `ScreenshotPlaceholder` becomes a `reportlab.platypus.Image`, and the file name is already
   in the lesson data, so it is a one-line change per shot.
3. Regenerate: `python3 tools/gen_training_guides.py` (needs `reportlab`, see the
   generator's docstring).
4. `python3 tools/test_training_guides.py` and commit the PDFs and `CONTENT.sha256`.

The gate checks the words in the PDFs, not the pictures. When the first real
screenshot lands, add a check that every lesson's `screenshot` file exists — until
then that check would fail on all nine, which teaches nobody anything.

---

## What the guides will look like

A5, six or seven pages each: a title page with the audience and the demo account, one
page per lesson, an "If something goes wrong" page that names **Help & Support** and
says not to delete a record to fix a mistake. Generated, so the nine stay consistent
and a screen rename is one commit rather than nine.

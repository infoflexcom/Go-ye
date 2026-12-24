# Video tutorial scripts and storyboards

Phase 7.3. Five videos, 2–3 minutes each, covering the things a new user does in their
first week. Each has a shot-by-shot storyboard, the words to say, and the five
translation slots the brief requires: **Yoruba, Hausa, Igbo, French and Pidgin**.

**How to use this document.** Each script is written to be read aloud at a measured
pace — roughly 140 words a minute, so a 300-word script is about two minutes with the
screen pauses. The `[PAUSE]` marks are where the picture does the work, and they are
not optional: a video that narrates every tap is exhausting in a room of twenty.

**Nothing here names a screen that does not exist.** `tools/test_training_guides.py`
checks the scripts for invented screens as well as the PDFs.

---

## Production notes

| Thing | Decision | Why |
|---|---|---|
| Length | 2:00–2:40 | Long enough to teach one thing, short enough to watch between services |
| Aspect | 1080×1920 (phone, vertical) for the first three; 1920×1080 for the last two | A soul-winner watches on a phone, held vertically; a leader is shown a laptop or a projector |
| Captions | burned in, English; a `.srt` delivered beside each video | Most people watch with sound off the first time |
| Voice | one voice per language, not machine-read | A synthetic voice mispronounces every Nigerian name, and a name read wrong is a person not trusted |
| Music | none | It competes with the words in a noisy room |
| Data | the demo tenant, reset before recording | The numbers in the video are the numbers in the course |
| Never shown | a real convert's name, phone, address, or a real church's dashboard | A training video is forwarded |

**The translation slots.** For each video there is an `i18n/` block listing the five
languages and the exact lines that need a human speaker. The English column is the
script; the other five are deliberately empty. Machine translation of "Promote to
member" or "consent" produces something a parish will not recognise, so these are
recorded by a person who speaks the language the parish actually speaks. When a
language is not recorded, the English track with burned-in captions is the fallback —
never a synthesised voice in that language.

---

## Video 1 — "Add a convert in 60 seconds" (2:10)

**For:** soul-winners, follow-up workers, parish pastors.
**Teaches:** the New Decision form, including consent.
**Shot in:** `soulwinner@goye.test`.

### Storyboard

| # | Time | Picture | Words |
|---|---|---|---|
| 1 | 0:00–0:12 | A street corner, a phone in a hand. Then the app opening. | "Somebody just said yes. This is the sixty seconds that decides whether they are followed up or forgotten." |
| 2 | 0:12–0:25 | **Converts** screen, then the **+** button pressed. | "Open Converts. Tap the plus." [PAUSE 2s] |
| 3 | 0:25–0:45 | The New Decision sheet, name being typed slowly enough to read. | "Their full name — ask them how they write it. A name spelled the way it sounds is somebody the follow-up worker cannot find again." |
| 4 | 0:45–1:05 | Phone number entered; the WhatsApp field pointed at. | "Their phone number. If their WhatsApp is a different number, put that too — a call is not the same as a message that reaches them." |
| 5 | 1:05–1:20 | Address typed. | "Street and area. Enough to plan a visit, not a form to fill in." |
| 6 | 1:20–1:32 | Language chosen from the list. | "Their language, so the messages that follow are in a language they read." |
| 7 | 1:32–1:45 | The unit field highlighted, already correct. | "The unit is already your parish. Leave it." [PAUSE 1s] |
| 8 | 1:45–2:00 | The consent paragraph, read aloud with the person; the box ticked. | "Read this to them, and only tick it if they agree. The app will not save without it — that is the church's protection as much as theirs." |
| 9 | 2:00–2:10 | **Save** pressed; the sheet closes instantly; the badge at the top. | "Save. It is already on the phone — watch the badge. It sends itself." |

### Narration (read aloud, ~300 words)

> Somebody just said yes. What happens in the next sixty seconds decides whether
> they are followed up, or forgotten.
>
> Open Converts. Tap the plus.
>
> Their full name. Ask them how they write it. A name spelled the way it sounds is
> a person the follow-up worker cannot find again.
>
> Their phone number. If their WhatsApp is a different number, add that as well.
>
> Their address — street and area is enough. It is how a visit gets planned, and it
> is the first thing erased if they ever ask to be forgotten.
>
> Their language, so what we send them is something they can read.
>
> The unit is already your parish. Leave it.
>
> Now read this part to them. It asks their permission to keep their details. Only
> tick it if they agree. The app will not save without it, and that protects the
> church as much as it protects them.
>
> Save. The screen closes at once — that is not an error. It is already on your
> phone. Watch the badge at the top: it tells you whether it has reached the server,
> and it sends itself when the network comes back.

### `i18n/` — translation slots

| Language | File | Status |
|---|---|---|
| Yoruba | `i18n/01-add-convert.yo.txt` | ⬜ to record |
| Hausa | `i18n/01-add-convert.ha.txt` | ⬜ |
| Igbo | `i18n/01-add-convert.ig.txt` | ⬜ |
| French | `i18n/01-add-convert.fr.txt` | ⬜ |
| Nigerian Pidgin | `i18n/01-add-convert.pcm.txt` | ⬜ |

> Pidgin is not a translation of the English for people who cannot read English — it
> is the language the street in Lagos actually uses, and it should be written by
> somebody who speaks it, not converted word for word. The app already ships a Pidgin
> catalogue (`GoYeLanguage.pcm`); the script should use the same words the app uses,
> so the video and the screen say the same thing.

---

## Video 2 — "Today: your follow-up list" (2:20)

**For:** follow-up workers, parish pastors.
**Teaches:** Today, the outcome note, and why a task stays open.
**Shot in:** `followup@goye.test`.

### Storyboard

| # | Time | Picture | Words |
|---|---|---|---|
| 1 | 0:00–0:15 | Phone in hand, morning light; **Today** opening with an overdue item at the top. | "This is your list. Not everyone in the church — the people who need you today." |
| 2 | 0:15–0:35 | The overdue item pointed at. | "Overdue first. Somebody did not get a call yesterday, and the list puts them where you cannot miss them." |
| 3 | 0:35–0:55 | The record opened: phone, address, "last contacted 9 days ago". | "Tap a name: their number, their street, and how long it has been. Nine days is how you know this call cannot wait for Saturday." |
| 4 | 0:55–1:15 | A phone call made (off-screen), then back to the app. | "Call. Pray with them. Visit if you can." [PAUSE 2s] |
| 5 | 1:15–1:40 | **Done** tapped; the outcome field typed into. | "Then tap Done and write one line. 'Prayed with her, coming Sunday.' That line is what the next worker reads in a month." |
| 6 | 1:40–2:00 | Save pressed; the item leaves the list. | "Save. It leaves your list — that is what finished looks like." |
| 7 | 2:00–2:20 | A different item left open, deliberately. | "If you cannot reach somebody, leave it open and tell your parish pastor. Ticking it to clear your list hides a person who needs help." |

### Narration (~320 words)

> This is your list. Not everyone in the church — the people who need you today.
>
> Overdue comes first. Somebody did not get their call yesterday, so the list puts
> them where you cannot miss them.
>
> Tap a name. You see their number, their street, and how long it has been since
> anybody spoke to them. When it says nine days, you know this one cannot wait for
> Saturday.
>
> Call them. Pray with them. Visit if you can.
>
> Then come back, tap Done, and write one line: prayed with her, coming Sunday. That
> line is what the next person reads in a month's time — it is the difference between
> a tick and a visit that happened.
>
> Save. The task leaves your list, because it is finished.
>
> And if you cannot reach somebody? Leave it open, and tell your parish pastor. A
> tick with no note, to clear your list, hides somebody who needs help. The list is
> not the work. The person is the work.

### Translation slots

Same five files, numbered `02-followup`.

---

## Video 3 — "Working with no network" (2:00)

**For:** everyone who adds records in the field.
**Teaches:** the offline queue, the badge, and the one thing that loses data.

### Storyboard

| # | Time | Picture | Words |
|---|---|---|---|
| 1 | 0:00–0:15 | Signal bars dropping to nothing; the app still open and working. | "The street where somebody says yes is often the place with the worst signal. That is expected." |
| 2 | 0:15–0:35 | The New Decision form, filled, saved with data off. | "Fill the form as normal. Save. It works exactly the same." |
| 3 | 0:35–0:55 | The badge reading **"Offline · 1 to sync"**. | "Watch the badge at the top. Offline, one to sync: that record is on your phone, waiting." |
| 4 | 0:55–1:15 | A second record added; badge to **"Offline · 2 to sync"**. | "Add the next person. Two to sync. Nothing is lost, and you do not have to type anything again." |
| 5 | 1:15–1:40 | Signal returns; the badge clears to **"Offline"** then disappears. | "When the network comes back, the app sends them by itself. You do not press anything." |
| 6 | 1:40–2:00 | A phone with the app being uninstalled — crossed out in red. | "The one thing that loses data is uninstalling the app, or wiping the phone, before it has sent. Do not do that to fix a badge. The badge is not a fault." |

### Narration (~280 words)

> The street where somebody says yes is often the place with the worst signal. That
> is expected. It is why the app saves to the phone first.
>
> Fill the form as normal. Save. It works exactly the same with no network at all.
>
> Now look at the badge at the top. "Offline, one to sync." That means one record is
> on your phone, waiting to be sent. It is safe there.
>
> Add the next person. Two to sync. Nothing has been lost, and you will not have to
> type any of it again.
>
> When the signal comes back, the app sends them by itself. You do not press
> anything, and you do not have to keep the app open.
>
> The one thing that loses data is uninstalling the app, or wiping the phone, before
> those records have gone. So do not uninstall it to fix a badge. The badge is not a
> fault — it is the app being honest with you.

### Translation slots

Same five files, numbered `03-offline`.

---

## Video 4 — "The dashboard, read properly" (2:40)

**For:** all leaders, parish pastors first.
**Teaches:** direct vs total, follow-up completion, neglected converts.
**Shot in:** the wide layout, `parish.leader@goye.test` then `country.leader@goye.test`.

### Storyboard

| # | Time | Picture | Words |
|---|---|---|---|
| 1 | 0:00–0:20 | The parish dashboard, all tiles. | "Every number here is about people. Each one is a decision waiting to be made." |
| 2 | 0:20–0:50 | Total converts pointed at; then direct and total side by side for the country leader. | "For a parish, total and direct are the same. For a country leader they are not: two direct, one hundred and twenty-six total. Both are right — direct is what head office registered, total is everyone you are answerable for." |
| 3 | 0:50–1:15 | Contacted within 24h. | "Contacted within twenty-four hours. Below half is the number to act on this week, before anything else." |
| 4 | 1:15–1:40 | Follow-up completion. | "Done divided by due. If it is low, look at Today before you look at people." |
| 5 | 1:40–2:10 | Neglected converts. | "This is the list for Saturday. People nobody has contacted in a week." |
| 6 | 2:10–2:40 | **Units**, then a child opened. | "And to find the parish that is behind: open Units, pick the lowest, go down again. Three taps from a country." |

### Narration (~360 words)

> Every number on this screen is about people, and each one is a decision waiting to
> be made.
>
> Start with converts. For a parish, total and direct are the same number — there is
> nothing underneath you. For a country leader they are very different: two direct,
> one hundred and twenty-six total. Both are right. Direct is what head office
> registered itself. Total is everyone that leader is answerable for. Reading the
> wrong column is the most common mistake in the first week.
>
> Contacted within twenty-four hours. This is the share of your people somebody spoke
> to yesterday. Below half, that is the number to act on this week, before anything
> else.
>
> Follow-up completion is done divided by due. If it is low, look at the Today list
> before you look at people — usually the work is not being marked, not not being
> done.
>
> Neglected converts. Nobody has contacted these people in a week. This is your list
> for Saturday, and it is the one number on the page that names people rather than
> counting them.
>
> And when you lead more than one parish: open Units, pick the child with the lowest
> completion, then go down again. Three taps takes a country leader to the parish
> that is behind.
>
> A dashboard read for two minutes and acted on once is worth more than one read for
> twenty and acted on never.

### Translation slots

Same five files, numbered `04-dashboard`.

---

## Video 5 — "Members, and promoting a convert" (2:10)

**For:** parish pastors and parish admins.
**Teaches:** adding a member, and promoting instead of re-adding.

### Storyboard

| # | Time | Picture | Words |
|---|---|---|---|
| 1 | 0:00–0:20 | **Members** list with the search field and **+**. | "Members are people already in the church. It is a different list from converts on purpose." |
| 2 | 0:20–0:45 | Search typed; a name found. | "Search before you add. If they are already here, stop — the same person counted twice is visited twice." |
| 3 | 0:45–1:10 | **+** pressed; the form; Save. | "For somebody new to the church, tap plus and fill it in like a convert." |
| 4 | 1:10–1:40 | A convert record opened; **Promote to member** pressed. | "But if they came in as a convert and have settled: open their convert record, and use Promote to member." |
| 5 | 1:40–2:10 | The member list again, with the promoted person in it. | "They now appear here, and their history stays under one name — who won them, who followed them up. Adding them as a member instead would split one person into two records, and neither would be true." |

### Narration (~300 words)

> Members are the people already in the church. It is a different list from converts,
> on purpose — one is the people we have just reached, the other is the people who
> are here.
>
> Before you add anyone, search. If they are already in the list, stop. A person
> counted twice is a person visited twice, and the second visit is wasted.
>
> For somebody new to the church, tap the plus and fill it in just like a convert:
> name, number, address, language. Save.
>
> But if they came in as a convert, and have now settled in the church, do not add
> them as a member. Open their convert record instead, and use Promote to member.
>
> They now appear in Members, and their history stays under one name: who won them,
> who followed them up, everything. If you had added them as a new member instead,
> one person would be two records, and neither would be the whole truth about them.

### Translation slots

Same five files, numbered `05-members`.

---

## Delivery

| Item | Where |
|---|---|
| Masters (English) | `docs/training/videos/` — not committed; they are tens of megabytes. Listed in `docs/training/videos/README.md` with a checksum once recorded |
| Captions | `docs/training/videos/*.en.srt`, committed — text, small, and the version a translator works from |
| Translation scripts | `docs/training/videos/i18n/*.txt` — the five languages, one file per video |
| Playback | linked from **Help & Support** once hosted; the app does not ship video, because a 40 MB app on a 2G phone is a download nobody finishes |

The scripts above are the deliverable for 7.3. Recording them needs a phone, a quiet
room and one speaker per language — none of which a repository can supply, and none of
which should be faked with a synthesised voice.

# Quick-start cards — one page per role

Phase 7.4. Print the cards for the roles in the room; each one is a single page and
stands alone. The account details are the demo tenant's
([`DEMO_ENVIRONMENT.md`](DEMO_ENVIRONMENT.md)); on a real deployment the parish
office hands out the equivalent.

Every card is written to be read aloud by somebody who has never opened the app,
and every screen it names exists in the app today. If a card names a button that is
not there, the card is wrong — fix the card before the course.

---

## For everyone: the three things that matter

1. **A convert is a person you have just spoken to.** Add them the same day, while
   you remember the street. The form takes under a minute.
2. **No network is not a reason to stop.** The record is saved on the phone and
   sends itself. The badge at the top says how many are waiting.
3. **Never delete to fix a mistake.** Ask before deleting. Deleting erases a person's
   details everywhere and cannot be undone.

---

## Soul-winner

`soulwinner@goye.test` · password `DemoTrain2026`

| Step | What you do |
|---|---|
| 1 | On a real deployment: sign in with your **phone number** (your parish registered it) and the code you are sent. On the demo tenant: the email above and the password, because its SMS is mocked. |
| 2 | Tap **Converts**, then the **+** button. |
| 3 | Fill: **full name**, **phone/WhatsApp**, **address**, their **language**. |
| 4 | Choose the **unit you are registering under** — it is pre-filled with your parish. Leave it unless your leader told you otherwise. |
| 5 | Tick the **consent** box. This is required: the person must agree to their details being stored. Read it to them if they cannot read it. |
| 6 | **Save.** The sheet closes immediately. That is correct — it is saved on the phone even with no network. |
| 7 | Watch the badge at the top. "3 to sync" means three records are waiting to send; it clears by itself. |

**The one mistake to avoid:** pressing Save twice because nothing seemed to happen.
It did happen. Pressing again makes a duplicate.

---

## Follow-up worker

`followup@goye.test` · password `DemoTrain2026`

| Step | What you do |
|---|---|
| 1 | Sign in. Open **Today**. |
| 2 | The list is everyone due today **and everyone overdue** — overdue first is the point of the list. |
| 3 | Tap a person. You see their phone, their address, and how long since anybody contacted them. |
| 4 | Call, pray with them, or visit. Then come back and tap **Done**. |
| 5 | **Write one line of outcome** ("prayed with her, coming Sunday"). The app refuses to mark a task done without it, because a tick with no note tells the next worker nothing. |
| 6 | If you cannot reach somebody, leave the task open and tell your parish pastor. Do not mark it done to clear your list. |

**Why the same person disappears from Today:** Today shows *pending* tasks only. A
finished task is gone from the list by design and still counted in the completion
rate on the dashboard.

---

## Parish pastor / parish admin

`parish.leader@goye.test` · password `DemoTrain2026` · **Parish 1 Area 1**

### Add a convert yourself

**Converts → +** → name, phone, address, language, consent → **Save**. Same form as
a soul-winner's; you register under your own parish.

### Add a member

**Members → +**. A member is somebody already in the church, not a new decision.
A convert who is baptised and settled should be **promoted to member**, not added a
second time — adding them twice is the most common data error in the first month.

### Read your dashboard

| Number | What it means for you |
|---|---|
| **Total converts** | every convert in your parish. For a parish pastor, direct and total are the **same number** — you have no parishes underneath you. |
| **Contacted within 24h** | the share of your converts somebody spoke to in the last day. Below 50% is the number to act on. |
| **Follow-up completion** | done ÷ (done + due). If it is low, look at **Today** before looking at people. |
| **Neglected converts** | nobody has contacted them in a week. This is your list for Saturday. |
| **Baptised % / Planted %** | how far your converts are moving, not how many you have. |

You also have **the tour on first sign-in**. If you skipped it, **Help & Support →
Show me the tour again**.

---

## Area leader

`area.leader@goye.test` · **Area 1 Zone 1**

* Your dashboard totals cover **every parish under the area**; *direct* is only what
  was registered under the area itself.
* **Units** lists your parishes. Open one to see its dashboard exactly as its pastor
  sees it — that is how you find the parish that is behind.
* You can **add a convert** at your own level (the spec allows every level to
  register). Prefer the parish unless the person genuinely belongs above it.
* Moving a convert between parishes is yours or above — that is why a parish cannot
  quietly move its own data.

## Zone / province / region / country leader

`zone.leader@goye.test` · `province.leader@goye.test` · `region.leader@goye.test` ·
`country.leader@goye.test`

The same screen at four sizes, and the same distinction every time:

* **Direct** — registered under *your* unit.
* **Total** — your unit and everything below it.

On the demo tenant, the country leader for Nigeria sees **2 direct, 126 total**. A
country leader who reports 2 converts has read the wrong column. Check it with:

| Account | direct | total |
|---|---|---|
| `admin@goye.test` (no unit — everything) | 4 | **252** |
| `country.leader@goye.test` | 2 | **126** |
| `parish.leader@goye.test` | 2 | **2** |

**Drill down in this order:** dashboard totals → **Units** → the child that is lowest
→ that child's dashboard → repeat. Three taps gets a country leader to the parish
that is behind.

---

## Admin (head office)

`admin@goye.test` · password `DemoTrain2026` · **no unit**

| Screen | What it is for |
|---|---|
| **Dashboard** | the whole country. Direct means conversions registered at head office itself — usually a handful, and never the number to quote. |
| **Units** | open any country, then region, down to parish. Admin is the only role that can create a country. |
| **Messages** | the SMS budget and its usage. Every OTP costs money; a parish asking for five codes in a minute is a budget line. This is Admin-only and the API refuses it for everyone else. |

**There is no Users screen in the app, and this card will not pretend there is.** An
Admin cannot add a parish's users from the client: accounts are created through the
API (`POST /users`, Admin-only) and the first Admin by the bootstrap script. The
practical answer for "add my follow-up worker" in a parish is a support request, and
[`HELPDESK.md`](HELPDESK.md) §2 lists it as something support may **not** do for a
caller — it goes to the parish's own admin or to head office. If a course needs to
demonstrate creating a user, do it against the API, not the screen.

**Admin is not a super-user for records.** Admin can see everything and change
structure; it should not be the account that fixes a parish's converts. That account
is a last resort and every action is on the audit trail.

---

## The five things a room always asks

1. **"Why did no code arrive?"** The demo tenant's SMS is mocked. Use the password.
   On a real deployment, check the number with the parish office, wait a minute, and
   tap *Send code* **once**.
2. **"Is my work saved?"** If the badge says "Offline" the queue is empty and
   everything is sent. If it says "3 to sync", three records are on the phone and
   safe.
3. **"Can I use my own phone?"** Yes. Anything you add stays on that phone until it
   reaches the server, so do not uninstall the app to "fix" it.
4. **"The numbers look wrong."** Nine times in ten it is direct vs total
   ([`HELPDESK.md`](HELPDESK.md) §4). Check those four rules first.
5. **"How do I get help?"** **Help & Support** in the sidebar (or in *More* on a
   phone) — the five answers, plus WhatsApp and a call button for the helpdesk.

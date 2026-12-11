# The demo and training environment

Phase 7.6. A database you can hand to a facilitator, let a class of twenty add
converts to, and then put back the way it was.

**This is a separate tenant. It is not production, and it must not be.** Every
account here shares one password, which is printed in this document on purpose —
so it can only ever exist where a shared password is acceptable, which is a room
of people learning.

---

## 1. What you get

One command builds a database that is ready to teach from:

```
NODE_ENV=staging \
DATABASE_URL=postgresql://goye_app:…@demo-host:5432/goye \
DATABASE_ADMIN_URL=postgresql://goye_master:…@demo-host:5432/goye \
  npx tsx src/db/scripts/demo-tenant.ts --reset
```

It produces:

| Thing | Count | Why that number |
|---|---|---|
| Org units | 126 | 2 countries × 2 regions × 2 provinces × 2 zones × 2 areas × 2 parishes, plus the levels above — the real hierarchy shape, small enough to hold in the head |
| Converts | 252 | 2 owned directly by **every** one of the 126 units, at every level — so a leader at any level has something of their own to see, and a leader's totals differ from their direct count |
| Members | 252 | same rule: 2 per unit, 126 units |
| Follow-up tasks | 128 | overdue, today, tomorrow and later, for the one parish the exercises use |
| Demo accounts | 9 | one per role |
| Password | `DemoTrain2026` | every demo account |

The nine accounts and the unit each one owns:

| Role | Email | Unit | What it teaches |
|---|---|---|---|
| `ADMIN` | `admin@goye.test` | none (global) | global total, one country opened individually, the SMS budget |
| `COUNTRY_LEADER` | `country.leader@goye.test` | Nigeria | one country end to end, regions compared |
| `REGION_LEADER` | `region.leader@goye.test` | Lagos Region | everything under the region |
| `PROVINCE_LEADER` | `province.leader@goye.test` | Nigeria Province 1 | zones under the province |
| `ZONE_LEADER` | `zone.leader@goye.test` | Zone 1 NG | areas under the zone, plus the zone's own converts |
| `AREA_LEADER` | `area.leader@goye.test` | Area 1 Zone 1 | parishes side by side |
| `PARISH_PASTOR_ADMIN` | `parish.leader@goye.test` | Parish 1 Area 1 | converts, promotion to member, today's follow-up |
| `SOUL_WINNER` | `soulwinner@goye.test` | Parish 1 Area 1 | the 60-second form, working offline |
| `FOLLOWUP_WORKER` | `followup@goye.test` | Parish 1 Area 1 | today's list, marking done, an overdue task |

`npx tsx src/db/scripts/demo-tenant.ts --list` prints that table from the code
itself, so it cannot drift from what the script creates.

### The numbers, measured

Run against a local Postgres on 2026-12-09:

```
demo-tenant: seeded 126 units, 255 users, 252 converts, 252 members, 0 tasks
demo-tenant: 9 demo accounts ready, password DemoTrain2026
demo-tenant: 128 follow-up tasks for the parish that the guides use
             (overdue, today, tomorrow and done)
```

and the visibility rule, checked by signing in as three of them and reading
`GET /dashboards/me`:

| Account | direct converts | total converts | total members |
|---|---|---|---|
| `admin@goye.test` | 4 | **252** | 252 |
| `country.leader@goye.test` | 2 | **126** | 126 |
| `parish.leader@goye.test` | 2 | **2** | 2 |

That is the whole product in one table: Admin sees everything, a country leader
sees half of it, a parish sees its own. Every exercise in
[`TRAIN_THE_TRAINER.md`](TRAIN_THE_TRAINER.md) starts by asking a class to predict
those three numbers before anyone touches a screen.

---

## 2. Resetting it

```
… demo-tenant.ts --reset
```

drops every table and rebuilds. Run it between sessions, or before a
demonstration to the directorate, and the environment is exactly as it was on the
first day.

**The guard.** `--reset` is refused when `NODE_ENV=production` unless `--force`
is also given:

```
demo-tenant: refusing to reset demo-host:5432/goye because NODE_ENV=production.
A demo tenant is a separate database. If you really mean this one, run with
--force and say so in the change record.
```

Before touching anything the script prints the database it is about to wipe, by
host and database name — never by connection string, because that would put a
password in a terminal scrollback and in whatever log the terminal writes to.

### Without `--reset`

The script is idempotent. Run without `--reset` and it leaves the hierarchy and
every convert the class added alone, and only repairs the nine demo accounts
(upsert on email). That is what a facilitator wants between two sessions of the
same course, or after somebody changed the parish password to see what would
happen.

---

## 3. Where it runs

| Option | Cost | When |
|---|---|---|
| A local Postgres + the API on a laptop, `docker compose up` | £0 | a classroom with one projector, or a facilitator rehearsing |
| A second RDS instance in the same Terraform stack | ~$15/month (db.t4g.micro, single-AZ) | a course running over weeks, or several facilitators in different cities |
| A copy of production restored into the demo database | £0 extra | rehearsing a course against real-shaped data — **only** with the personal data erased first (`docs/SECURITY.md`) |

The repository does not create a second RDS instance today:
`infra/terraform` builds one database per environment (`staging`, `prod`). A demo
tenant is `staging` with `--reset`, which is why the script's guard is on
`NODE_ENV` rather than on a hostname — the same code protects a demo box that
somebody stands up in a diocese's account.

**Never** point this at production. The accounts share a password; on a real
database that is a breach, not a convenience.

---

## 4. What the demo environment deliberately does not have

* **No real SMS.** The SMS channel is the mock provider unless a vendor key is
  configured, so an OTP sent to a demo phone number is swallowed. This is exactly
  why every demo account has a password: a classroom cannot wait for a code that
  will never arrive. `docs/training/HELPDESK.md` tells a facilitator what to say
  when someone asks "why did no code come?".
* **No push notifications.** Same reason. The follow-up tasks still appear in
  "Today"; they just do not ring the phone.
* **No WhatsApp share links to real numbers.** The tract share screen builds a
  `wa.me` link; on a demo it opens WhatsApp on the facilitator's own phone, which
  is fine for a demonstration and should not be done fifty times.
* **No signed Windows installer or store build.** The demo runs the API and a
  client built locally (`flutter build windows` or a debug APK). The signed
  artefacts are Phase 6 and need the credentials in
  `docs/CREDENTIALS_NEEDED.md`.

---

## 5. Handing it to a facilitator

1. Run the script with `--reset` the evening before.
2. Run it again with `--list` and paste that output into the course chat. It is
   the account table, generated from the code that creates the accounts.
3. Print [`QUICK_START_CARDS.md`](QUICK_START_CARDS.md) and
   [`ONBOARDING_CHECKLIST.md`](ONBOARDING_CHECKLIST.md).
4. At the end of the course, `--reset` again, so the next course starts clean.

The one thing a facilitator must not do is hand out a *production* login so that
"the data looks real". The demo tenant has the same shape and the same rules; if
the training needs real data, restore it into the demo database and erase the
personal fields first.

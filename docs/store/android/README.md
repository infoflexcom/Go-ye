# Google Play listing — Go-Ye

Everything needed to submit `com.infoflex.goye` to Play. Copy from here into the
Play Console; do not retype, because the character counts are the limits.

| Field | Limit | This listing |
|---|---|---|
| App name | 30 | `Go-Ye` (5) |
| Short description | 80 | 74 |
| Full description | 4000 | ~1,780 |

---

## App name

```
Go-Ye
```

The Play Console requires the app name to be unique-ish; if `Go-Ye` is taken,
`Go-Ye: Soul Winning` fits and still says what it is.

---

## Short description (74 / 80)

```
Soul-winning and follow-up for RCCG parishes, built for offline field work.
```

Character count is deliberate: 74 leaves room under the 80 limit for a locale
variant, and Play truncates with an ellipsis rather than wrapping — a description
that ends mid-word reads as carelessness.

---

## Full description

```
Go-Ye is the soul-winning and follow-up portal for RCCG parishes: record a person
who gave their life to Christ, follow them up until they are planted in a parish,
and see every level of the church's outreach from one dashboard.

BUILT FOR THE FIELD, NOT THE OFFICE

Most soul-winning records are lost in the gap between the outreach and the church
office. Go-Ye closes it. A soul winner records a convert on a phone, at the
outreach, in under a minute — and it stays on the phone until it reaches the
server, so a parish with no signal loses nothing.

• Record a convert in about 40 seconds: name, phone, where they were reached.
• Works with no network. Records queue on the device and send themselves.
• Follow up on time: the app shows who has not been contacted in 24 hours, and a
  reminder that fires once is better than a list nobody opens.
• Every role sees exactly its own scope — a parish sees its parish, a zone its
  zone, and never a sibling's records.
• English, Yorùbá, Hausa, Igbo, French and Pidgin. Chosen once, remembered.
• A phone from 2016 with 2 GB of RAM is a supported device, not a compromise.

FOR EVERY LEVEL OF THE CHURCH

A soul winner records. A parish pastor follows up. A zone, area, province, region
and country see the same numbers rolled up, each at their own level. One convert
created on one phone appears on the dashboard of every leader above, without
anyone retyping anything.

MEMBERS AND TRACTS

Members are tracked separately from converts, with their follow-up and their
parish. Gospel tracts can be recorded and shared, so the question "how many
tracts did we give out this month" has an answer.

BUILT BY INFOFLEX

Go-Ye is built by Infoflex for the RCCG Evangelism Directorate.

Your data belongs to your church. Records are only visible to the leaders whose
scope they fall in, and the app asks for nothing it does not need.
```

**Do not** claim numbers here. "40 seconds" is the Phase 5 target and the form
length the app was built to; if you want a measured figure in the listing, measure
it in the pilot first. A store description is a promise, not marketing.

---

## Graphics

| Asset | Requirement | Status |
|---|---|---|
| App icon | 512×512 PNG, no transparency | **generated:** `play-icon-512.png` (see note below) |
| Feature graphic | 1024×500 PNG or JPEG, **no transparency**, no text near the edges | **must be produced** — see the brief below |
| Phone screenshots | min 2, max 8; 16:9 or 9:16, ≥1080 px on the long edge | **must be captured** — see the shot list |
| 7-inch tablet | optional | skip |
| 10-inch tablet | optional | skip |

### About the icon file

`docs/store/android/play-icon-512.png` was produced here by compositing the app's
512×512 RGBA logo onto the brand navy `#102A56`, so the pixels are opaque and Play's
own rounding does not reveal a transparency artefact.

**One thing a designer should fix, and I could not.** The source logo has a faint
grey speckle in the transparent region outside the seal (11% of its pixels carry
partial alpha; there is scattered low-alpha grey right to the corners). It is
invisible in the app, where the logo sits on a pale surface, but against navy it
reads as a slightly mottled square. I tried to clean it by masking neutral-grey
pixels in the outer margin and it made the mark visibly ragged — the speckle overlaps
the seal's own anti-aliased edge — so I reverted rather than ship a worse icon. Two
acceptable fixes, either of which needs the original artwork:

- re-export the logo from source with a clean alpha channel, or
- crop the icon to just the circular seal (with ~4% margin) so no speckled corner
  survives.

Until then this file is **good enough to submit and not good enough to be proud of**.
That is a deliberate trade, recorded rather than hidden.

### Feature graphic brief (1024×500)

There is no designer on this project, so here is the whole brief:

- Background: the brand navy `#102A56` (`GoYeColors.navy`), flat.
- Left third: the Go-Ye logo from `assets/images/app_logo.png`, centred, about
  220 px tall, with white space around it.
- Right two-thirds: one sentence in white, ~44 px, two lines maximum:
  `Soul-winning and follow-up,` / `built for the field.`
  Font: Roboto (the Flutter default), medium weight.
- Bottom-right corner, 28 px, 70% white:
  `Built by Infoflex`

Nothing else. Play crops feature graphics on some surfaces, so all text stays
inside the middle 60% of the width.

### Screenshot shot list (in this order)

Order matters: the first two are what most people see before deciding.

1. **Dashboard, parish level** — the KPI tiles and the funnel. Seed data, not
   empties; an empty dashboard screenshot sells nothing.
2. **The convert form, half-filled** — shows how short it is.
3. **The follow-up list** — someone overdue in red, as the product uses it.
4. **Converts list with a search result** — shows density and Yorùbá labels.
5. **The same dashboard in Yorùbá** — proves the localisation claim.
6. **Offline banner + pending sync badge** — the differentiator, made visible.

Capture on a **360×640 dp phone at 1080×1920** so the long edge is ≥1080. Use the
`android-emulator.yml` runner or a real device; do not upscale a 720p screenshot.

---

## Data safety

Play's Data safety form is a legal declaration. These answers come from
`docs/PRIVACY_POLICY.md` and from what the API actually stores — check them against
the API before submitting, not against this file alone.

**Does your app collect or share any of the required user data types?** Yes.

| Category | Collected | Shared | Purpose | Optional? |
|---|---|---|---|---|
| Personal info → Name | Yes | No | App functionality | No — a convert record is a name |
| Personal info → Phone number | Yes | **Yes** — with the SMS provider, to deliver one-time login codes | App functionality, Account management | No |
| Personal info → Email | Yes | No | Account management (Admin sign-in) | Yes — Admin only |
| Location → Approximate | **No** | — | — | — |
| Financial info | **No** | — | — | — |
| Health and fitness | **No** | — | — | — |
| Messages | **No** — the app sends no SMS; the API does | — | — | — |
| Photos and videos | **No** | — | — | — |
| Files and docs | **Yes** | No | CSV exports the user triggers | Yes |
| App activity → Other user-generated content | Yes | No | Follow-up notes | Yes |
| App info and performance → Crash logs | **Yes** — only when `GOYE_SENTRY_DSN` is set | **Yes** — with Sentry | Analytics / Diagnostics | No |

**Why "no location, no photos" is a fact and not a guess.** `apps/mobile_desktop/`
depends on exactly five packages (Flutter, `flutter_localizations`,
`cupertino_icons`, `flutter_riverpod`, `intl`, `go_router`, plus the generated API
client) and declares **one** Android permission, `INTERNET`. There is no camera,
location, contacts or storage permission to collect anything with, and the API
stores no coordinates (`grep -r 'latitude\|longitude' apps/api/src` is empty). If a
future version adds one, this table and the privacy policy change together.

**Is all of the user data encrypted in transit?** Yes — HTTPS only; the desktop
updater refuses a non-TLS download outright.

**Do you provide a way for users to request that their data be deleted?** Yes —
`POST /privacy/:entity/:id/erase`, available to Admin, and the privacy policy names
the contact route. Link to it in the *App content* section.

**Data collected is:** required for the app to work, not for advertising, not for
tracking across other apps.

⚠️ **One answer to check carefully.** If a convert's record is created by a soul
winner, the *convert* is the data subject and did not install the app. Both stores
treat that as still "collected by your app". The privacy policy covers it; the Data
Safety form must not be filled in as if only the signed-in user's data were
involved.

---

## Content rating

Questionnaire answers, in the order Play asks:

| Question | Answer |
|---|---|
| Category | Reference, News, or Education → **Education** |
| Violence, blood, sexual content, profanity, drugs, gambling | **No** to all |
| User-generated content shared with other users | **No** — records are private to a hierarchy, not published |
| Users can interact / chat | **No** |
| Shares location | **No** |
| Purchases | **No** |
| Contains ads | **No** |
| Unrestricted web access | **No** |

Expected outcome: **Everyone / PEGI 3**. If Play returns anything higher, an answer
is wrong; re-read the questionnaire rather than accepting it.

---

## Target audience and other App content

- **Target age group:** 13+ (the app is for adults doing church outreach; Play's
  "Designed for Families" programme does not apply).
- **Is the app designed for children?** No.
- **App access:** *all functionality is restricted.* Provide the reviewer demo
  account — a `PARISH_PASTOR_ADMIN` with **email login** (not OTP: the reviewer has
  no Nigerian number). Put it in *App access → Instructions*, never in a screenshot.
  See `CREDENTIALS_NEEDED.md` §11.
- **News app:** No. **COVID-19 apps:** No. **Data deletion:** link the policy URL.
- **Privacy policy URL:** `https://goye.ng/privacy` (must be live before submission;
  the text is `docs/PRIVACY_POLICY.md`).

---

## Release track and rollout

Play's tracks are `internal → closed → open → production`. For this pilot:

| Track | Who | Duration | Gate to advance |
|---|---|---|---|
| **Internal testing** | up to 100 testers, instant review | 2–3 days | installs cleanly on a 2 GB device; sign-in works with a real OTP |
| **Closed testing** | 5 pilot parishes, by email list | 2 weeks | every Phase 5 pilot criterion met, no P0 crash |
| **Production** | staged: 10% → 50% → 100% | per day | crash-free ≥ 99.5% at each step |

Use **staged rollout** in production, and be ready to **halt** it: Play lets you stop
a rollout but not un-publish.

**Versioning.** `pubspec.yaml` `version: 0.5.0+5` → `versionName 0.5.0`,
`versionCode 5`. Play requires the `versionCode` to **increase for every upload**,
forever; it is not semver and cannot be reused. `android-release.yml` derives it
from pubspec, so bump the `+N` for every upload even when the version name is
unchanged.

**App signing.** Play App Signing: let Google hold the app signing key, and upload
with the keystore from `CREDENTIALS_NEEDED.md` §6 as the *upload* key. If the upload
key is lost, Google can reset it — if the app signing key is lost and Google is
**not** holding it, the app can never be updated again.

---

## Reviewer notes (paste into App access → Instructions)

```
Go-Ye is a church outreach record-keeping app for RCCG parishes in Nigeria.

Sign in with the account below. It holds a parish administrator role, so the
dashboard, converts, members, follow-up, tracts and units screens are all
populated with seeded data.

  Email: <demo email>       (set in CREDENTIALS_NEEDED.md §11)
  Password: <demo password>

The main flow to try: Convert → "New convert", enter a name and phone, save. The
record appears in Converts and on the Dashboard within a second.

Most app roles sign in by SMS one-time code instead of a password, because most
users have no email address. That path needs a Nigerian phone number, so this
review account uses email sign-in instead.

The app is in English by default. The language menu (top right) switches to
Yorùbá, Hausa, Igbo, French or Pidgin.
```

---

## Submission checklist

- [ ] App icon flattened to 32-bit PNG **without** alpha, 512×512
- [ ] Feature graphic 1024×500 produced from the brief
- [ ] ≥2 phone screenshots at 1080×1920, seeded data, in the order above
- [ ] Short description pasted (74 chars)
- [ ] Full description pasted
- [ ] Data safety completed, including the phone-number "shared with SMS provider"
- [ ] Content rating questionnaire completed → Everyone
- [ ] Privacy policy URL live and reachable **without** sign-in
- [ ] Demo account created on **staging only**, credentials in the App access form
- [ ] `.aab` uploaded to internal testing; `versionCode` incremented
- [ ] `tools/verify_android_release.py` passes — it now also refuses a release
      manifest without `INTERNET` (a real 6.3 defect: the permission was declared
      only in the debug and profile manifests, so a Play build had no network)
- [ ] Internal test install verified on a 2 GB device — the emulator job proves
      the layout and the debug build; it does **not** prove a release install, and
      the `INTERNET` defect above is exactly the class of bug that only appears
      there
- [ ] Signed by the upload keystore, **not** a debug key —
      `tools/verify_android_release.py` enforces this

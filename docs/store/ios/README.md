# App Store listing — Go-Ye

Submission pack for `com.infoflex.goye`. Copy from here into App Store Connect.

> **Read this first.** Unlike the Android pack, **no iOS build has ever been made**.
> There is no macOS runner in this project's CI and none in the sandbox this code
> was written in, so `ios.yml` is a stub that refuses to build (`if: false`) rather
> than pretending. Everything below is the paperwork and the configuration, written
> against the project as it exists; the build itself is unproven. Do not treat this
> document's existence as evidence that an `.ipa` works.

| Field | Limit | This listing |
|---|---|---|
| App name | 30 | `Go-Ye` (5) |
| Subtitle | 30 | `Soul winning & follow-up` (25) |
| Promotional text | 170 | 149 |
| Description | 4000 | 1,622 |
| Keywords | 100 (comma-separated) | 91 |

---

## App name and subtitle

```
Go-Ye
Soul winning & follow-up
```

If `Go-Ye` is taken in the App Store, `Go-Ye Portal` fits and is still recognisable
to a leader who has been told the name.

---

## Promotional text (149 / 170)

```
Record a convert in under a minute — on a phone with no signal. Go-Ye keeps the follow-up from being lost between the outreach and the church office.
```

Promotional text can be changed without a new binary, so it is the right field for a
pilot update ("now in Yorùbá", "faster on older phones").

---

## Description

```
Go-Ye is the soul-winning and follow-up portal for RCCG parishes: record a person
who gave their life to Christ, follow them up until they are planted in a parish,
and see every level of the church's outreach from one dashboard.

BUILT FOR THE FIELD, NOT THE OFFICE

Most soul-winning records are lost in the gap between the outreach and the church
office. Go-Ye closes it. A soul winner records a convert on a phone, at the
outreach — and it stays on the phone until it reaches the server, so a parish with
no signal loses nothing.

• Record a convert in seconds: name, phone, where they were reached.
• Works with no network. Records queue on the device and send themselves.
• Follow up on time: the app shows who has not been contacted in 24 hours.
• Every role sees exactly its own scope — a parish sees its parish, a zone its
  zone, and never a sibling's records.
• English, Yorùbá, Hausa, Igbo, French and Pidgin. Chosen once, remembered.

FOR EVERY LEVEL OF THE CHURCH

A soul winner records. A parish pastor follows up. A zone, area, province, region
and country see the same numbers rolled up, each at their own level. One convert
created on one phone appears on the dashboard of every leader above, without
anyone retyping anything.

MEMBERS AND TRACTS

Members are tracked separately from converts, with their follow-up and their
parish. Gospel tracts can be recorded and shared.

BUILT BY INFOFLEX

Go-Ye is built by Infoflex for the RCCG Evangelism Directorate. Your data belongs
to your church: records are only visible to the leaders whose scope they fall in,
and the app asks for nothing it does not need.
```

Same rule as Android: no numbers here that the pilot has not measured. (Counts were
taken from the text itself by script, not estimated.)

---

## Keywords (91 / 100)

```
church,soul winning,evangelism,follow up,converts,RCCG,parish,outreach,discipleship,offline
```

No spaces after the commas — every space is a wasted character. Do not repeat the
app name or the subtitle; App Store Connect indexes them already.

---

## Screenshots

| Device | Requirement | Status |
|---|---|---|
| App icon | 1024×1024, **opaque, no alpha** | **generated:** `app-icon-1024.png` — the same composite as the Play icon, and it carries the same faint speckle noted in `../android/README.md` |
| iPhone 6.9" (iPhone 16 Pro Max) | 1320×2868 — **required** | must be captured |
| iPhone 6.5" (iPhone 11 Pro Max) | 1242×2688 — required if no 6.9" | must be captured |
| iPad 13" | **required** — the project targets iPhone *and* iPad (`TARGETED_DEVICE_FAMILY = "1,2"`) | must be captured, or flip the family to `"1"` in `project.pbxproj` and say so in App Store Connect |

The iPad requirement is a decision, not an oversight: the app layout is responsive
(the shell switches at 900 dp, checked by `shell_test.dart`), so it *should* run on
an iPad — but nobody has looked at it on one. Either capture the shots from the
iPad simulator and check the layout by eye, or ship iPhone-only for the pilot and
say why. Do not ship `"1,2"` and submit iPhone screenshots; that is an automatic
rejection.

Use the **same six shots, same order, same seeded data** as the Android pack
(`../android/README.md` → *Screenshot shot list*). Consistency between the two
stores is free credibility: a reviewer comparing them should not see two products.

Capture on a real iPhone if one is available; the simulator renders text
differently and the screenshots will not match the app.

---

## App Privacy (nutrition labels)

Straight answers, from what the app and API actually do.

**Do you or your third-party partners collect data from this app?** Yes.

| Data type | Linked to the user | Used for tracking | Purposes |
|---|---|---|---|
| Contact Info → Name | Yes | No | App Functionality |
| Contact Info → Phone Number | Yes | No | App Functionality |
| Contact Info → Email Address | Yes | No | App Functionality |
| User Content → Other | Yes | No | App Functionality |
| Diagnostics → Crash Data | Yes | No | App Functionality |
| Identifiers → User ID | Yes | No | App Functionality |

**Not collected:** location, health, financial, browsing history, search history,
contacts, photos, audio, messages, purchases, advertising data.

**Tracking:** No. There is no advertising SDK, no IDFA, no analytics SDK — the app
has exactly seven dependencies and none of them is a tracker (see
`../android/README.md` → *Why "no location, no photos" is a fact*).

**Data retained after account deletion:** the record belongs to the church, not the
individual soul winner, so deleting an account does not delete converts that person
recorded. Say this explicitly in App Store Connect's notes — Apple asks, and an
evasive answer delays review.

---

## Review notes — the fields that get an app rejected

**Sign-in required?** Yes. Provide the demo account in *App Review Information*.
Apple's reviewer is not in Nigeria and has no Nigerian phone number, so the account
**must use email + password**, not OTP:

```
Email:    <demo email>
Password: <demo password>
```

Set these up on **staging only** — see `CREDENTIALS_NEEDED.md` §11.

**Notes for the reviewer** (paste verbatim):

```
Go-Ye is an internal record-keeping app for RCCG parishes in Nigeria.

Sign in with the account above. It holds a parish administrator role, so the
Dashboard, Converts, Members, Follow-up, Tracts and Units screens all contain
sample data.

To see the main flow: Converts → "+" → enter a name and a phone number → Save. The
record appears in the list and on the Dashboard.

Most real users sign in with an SMS one-time code rather than a password, because
most users have no email address. That flow requires a Nigerian phone number, so
this review account uses email sign-in.

No account is created inside the app: accounts are created by a church
administrator, which is why there is no "Sign up" button. This is intentional for
an organisation-managed app.

No location, camera, contacts or notification permission is requested.
```

**Export compliance:** the app uses only HTTPS (AES-256 via the OS TLS stack) and no
proprietary or non-standard cryptography. Answer **Yes** to "uses encryption" and
**Yes** to the exemption for standard OS-provided encryption
(`ITSAppUsesNonExemptEncryption` is now set to `false` in `ios/Runner/Info.plist`;
without it every upload stalls in "Waiting for Export Compliance").

---

## Signing and TestFlight

| Item | Value / where |
|---|---|
| Bundle ID | `com.infoflex.goye` — already in `Runner.xcodeproj` |
| Team ID | from the Apple Developer account (10 characters) |
| Distribution certificate | `.p12` + password, in Codemagic |
| Provisioning profile | App Store distribution, in Codemagic |
| App Store Connect API key | `.p8` + key ID + issuer ID, in Codemagic |

`ios.yml` cannot run: there is no macOS runner configured and the job is guarded
with `if: false`. The two paths forward are **Codemagic** (recommended — it provides
the Mac and holds the signing material, and its free tier covers a pilot) or a
GitHub macOS runner (10× the minute cost). Whichever is chosen, the steps are the
ones already written in `ios.yml`'s header comment:

```
flutter pub get
cd ios && pod install
flutter build ipa --release --export-options-plist=ExportOptions.plist
xcrun altool --upload-app --type ios --file build/ios/ipa/*.ipa
```

**TestFlight sequence:** internal (up to 100 testers, no review) → external
(requires Beta App Review, usually a day) → App Store submission.

---

## Submission checklist

- [x] `ITSAppUsesNonExemptEncryption = false` in `ios/Runner/Info.plist` (done;
      verified by parsing the plist)
- [ ] Demo account created on staging, email login, populated with seed data
- [ ] Screenshots captured on a real device, six in the Android order
- [ ] App Privacy answers entered exactly as the table above
- [ ] "Sign-in required" ticked, demo credentials in App Review Information
- [ ] iPad support decided: either `TARGETED_DEVICE_FAMILY` flipped to `"1"` **and**
      unticked in App Store Connect, or an iPad 13" screenshot captured
- [ ] Privacy policy URL live: `https://goye.ng/privacy`
- [ ] Build uploaded via Codemagic to TestFlight internal
- [ ] Internal test on a real iPhone: sign in, record a convert, see it on the
      dashboard, kill the app, reopen, record still present
- [ ] `.ipa` version matches `pubspec.yaml` (`0.5.0`, build 5)

**None of the build checklist above has been executed.** The configuration exists;
the first run will find what the configuration cannot.

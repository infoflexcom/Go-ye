# Getting Go-Ye onto an iPhone

**Status: the pipeline is written and ready. Nothing has been built, signed, uploaded
or installed, because Apple requires an account nobody on the build side has.**

This document is the answer to "what exactly do I do". Every step says what to click,
where the result goes, and **what proves it worked** — because the failure mode for
iOS is not an error message. It is `ios.yml` reporting green while nobody has ever
held the app.

Read this with `docs/OWNER_ACTIONS.md` open; item 3 there is this document.

---

## What is already done

| Thing | State |
|---|---|
| `apps/mobile_desktop/ios/` | Present: `Runner`, `Runner.xcodeproj`, `Runner.xcworkspace`, `RunnerTests` |
| **The Xcode project renders** | It did **not** at first: `project.pbxproj`, `Runner.xcscheme` and `RunnerTests.swift` were committed with Flutter's Mustache placeholders still in them (`{{#withSwiftPackageManager}}`), and `xcodebuild` reported *"The project 'Runner' is damaged"*. Repaired at the Phase 8 close; `tools/check_ios_project.py` now fails CI on any recurrence |
| Bundle identifier | `com.infoflex.goye` (same family as Android's `com.infoflex.goye`) |
| Workflow | `.github/workflows/ios.yml`, two jobs — see below |
| Signing steps | Written, with placeholders, in the `sign-and-upload` job |
| Gate defines | Passed to the build. This is the gap the old stub had: it built the app but never told it which account to use |

### The two jobs in `ios.yml`

| Job | Runs when | What it proves |
|---|---|---|
| `compile` | Every relevant push | The code **compiles for Apple's platform** and the widget tests pass. Needs no certificate |
| `sign-and-upload` | `vars.IOS_SIGNING_READY == 'true'` | A signed `.ipa` exists, is at least 1 MB, and can be uploaded to TestFlight |

The second job is gated on a repository **variable**, not a secret, and not on a person
remembering to uncomment something. Until it is set, the workflow reports a green
"waiting" state instead of a red X on every push — because a permanent red X teaches a
team to ignore red Xs, and a missing certificate is not a code defect.

---

## Step 1 — An Apple Developer account

1. Go to <https://developer.apple.com/programs/enroll/>.
2. Enrol as an **organisation** if the app ships under RCCG/Infoflex; a personal
   account cannot publish under an organisation's name and cannot be converted later.
3. You need: a D-U-N-S number for the organisation, a legal entity name, and a
   purchase order or card for **US$99/year**.

**What proves it worked:** signing in to <https://developer.apple.com/account> shows
your team, and the **Team ID** (10 characters, e.g. `A1B2C3D4E5`) appears under
*Membership details*. Write it down; you will paste it in step 4.

**Time:** 24–48 hours for organisation enrolment. Do this first — everything else
waits on it.

---

## Step 2 — Register the bundle identifier

1. In the developer portal: **Certificates, Identifiers & Profiles → Identifiers → +**.
2. Choose **App IDs → App**, then:
   - Description: `Go-Ye`
   - Bundle ID: **Explicit**, `com.infoflex.goye`
   - Capabilities: tick **Push Notifications** (the app registers a device token) and
     **Background Modes → Remote notifications** if you intend push in the pilot.
3. Save.

**What proves it worked:** the identifier is listed, and its identifier string is
exactly `com.infoflex.goye` — a mismatch here produces a build that signs and then
fails to install, with no useful message.

> If `com.infoflex.goye` is already taken by another account, the alternative is a
> new identifier (e.g. `ng.org.rccg.goye`). That is a change to
> `apps/mobile_desktop/ios/Runner.xcodeproj` **and** to the Android
> `applicationId` is *not* required — the two platforms may differ. Record the change
> in `docs/DECISIONS.md`.

---

## Step 3 — Create the app record in App Store Connect

1. <https://appstoreconnect.apple.com> → **My Apps → + → New App**.
2. Platform **iOS**, name **Go-Ye** (this is the public store name and must be unique
   across the store; have a second choice ready), primary language, bundle ID from
   step 2, SKU `goye-ios`.
3. Fill in the metadata in `docs/store/ios/` — the listing, keywords, App Privacy
   answers and review notes are already written there.

**What proves it worked:** the app appears in My Apps with a status of "Prepare for
Submission".

---

## Step 4 — Certificate and provisioning profile

You need two files. Both are base64-encoded into GitHub secrets, so keep the originals
somewhere safe (a password manager, not the repository).

### 4a. Distribution certificate

On a Mac (or via a CI key), in **Keychain Access → Certificate Assistant → Request a
Certificate From a Certificate Authority**, create a CSR. Then in the portal:

**Certificates → + → Apple Distribution** → upload the CSR → download the `.cer` →
double-click to install in Keychain → **export as `.p12`** with a password.

```bash
# What you put in the IOS_CERTIFICATE_P12 secret:
base64 -i Distribution.p12 | pbcopy          # macOS
base64 -w0 Distribution.p12                   # Linux
```

### 4b. Provisioning profile

**Profiles → + → App Store Connect** → select the App ID from step 2 → select the
certificate from 4a → name it `GoYe App Store` → download the `.mobileprovision`.

```bash
base64 -i GoYe_App_Store.mobileprovision | pbcopy
```

### 4c. App Store Connect API key (for uploading)

**Users and Access → Integrations → App Store Connect API → +**. Role
**App Manager**. Download the `.p8` **once** — Apple does not let you download it
again.

Note three values: **Key ID** (`ABC123DEFG`), **Issuer ID** (a UUID), and the `.p8`
file's contents.

---

## Step 5 — Put the credentials in GitHub

Repository → **Settings → Secrets and variables → Actions**.

### Secrets (encrypted)

| Name | Value | From |
|---|---|---|
| `IOS_CERTIFICATE_P12` | base64 of the `.p12` | 4a |
| `IOS_CERTIFICATE_PASSWORD` | the export password you chose | 4a |
| `IOS_PROVISIONING_PROFILE` | base64 of the `.mobileprovision` | 4b |
| `APPSTORE_KEY_ID` | Key ID | 4c |
| `APPSTORE_ISSUER_ID` | Issuer UUID | 4c |
| `APPSTORE_PRIVATE_KEY` | the `.p8` file's **contents** (the whole PEM block) | 4c |
| `GOYE_GATE_EMAIL` | the gate account's email | already used by Android/Windows |
| `GOYE_GATE_PASSWORD` | the gate account's password | already used by Android/Windows |

### Variables (not secret)

| Name | Value | Why a variable |
|---|---|---|
| `IOS_TEAM_ID` | the 10-character Team ID | Written into `ExportOptions.plist`; not sensitive |
| `IOS_SIGNING_READY` | `true` | **This is the switch.** Until it is `true`, the signing job does not run |

**What proves it worked:** the secrets list shows eight secrets and two variables, and
`IOS_SIGNING_READY` is exactly the string `true` — not `True`, not `yes`.

---

## Step 6 — Run it

**Actions → iOS — build, sign and upload → Run workflow**, with
`upload_testflight` ticked.

Or push a commit that touches `apps/mobile_desktop/**`.

**What proves it worked, in order:**

1. Job `iOS compile (no signing)` is green — the code compiles for Apple's platform.
2. Job `iOS sign, export .ipa, TestFlight` is green. Its log line
   `ipa: build/ios/ipa/GoYe.ipa (<n> bytes)` shows a size over 1,000,000.
3. The artefact `goye-ios-ipa` is downloadable from the run page. **Download it and
   check it exists** — a green run with no artefact has happened on other projects.
4. App Store Connect → TestFlight shows the build, first as "Processing", then
   "Ready to Test". Processing takes 10–30 minutes and can fail *after* a green CI
   run, which is why step 4 exists.
5. Install through TestFlight on a real iPhone, sign in with the gate account, and
   confirm the dashboard shows the same figures as Android and Windows.

**Only at point 5 is iOS verified.** Everything before it is a build.

---

## Step 7 — What to record

When it works, update these so the record matches reality:

- `docs/PHASE_8_VERIFICATION.md` §5 — the four steps it lists, with the date each was
  done.
- `PROGRESS.md` — the Phase 8 exit gate row 8.7.
- `docs/store/ios/` — any metadata Apple asked you to change during review.

---

## If something fails

**Almost nothing below has been executed.** These are the failure modes the pipeline
is written against — with the exception of the first row, which is the one it *did*
hit.

| Symptom | Cause | Fix |
|---|---|---|
| `No signing certificate "iOS Distribution" found` | The `.p12` did not import, or the keychain was not in the search list | Re-run step 4a; check the `security list-keychains` line in the log |
| `Provisioning profile doesn't match the bundle identifier` | The profile was made for a different App ID | Redo step 4b against the identifier from step 2 |
| `altool` — `Invalid Provisioning Profile` | The profile is expired (they last a year) | Download a fresh one; the calendar reminds you |
| `The project 'Runner' is damaged and cannot be opened due to a parse error` | The `project.pbxproj` still contains `{{#...}}` template markers | `python3 tools/check_ios_project.py` names the line. This was the repository's actual state; it is now a CI failure rather than a surprise on the runner |
| Build green, no `.ipa` | `flutter build ipa` wrote somewhere else | Check `apps/mobile_desktop/build/ios/ipa/`; the verify step should have failed first |
| TestFlight "Invalid Binary" | An Info.plist key is missing, often `ITSAppUsesNonExemptEncryption` | It is already set; check `apps/mobile_desktop/ios/Runner/Info.plist` |
| App installs but cannot sign in | `GOYE_GATE_*` secrets missing, so the build has no account | Set them; the defines are already passed by the job |

---

## What this document does not claim

It does not claim iOS works. It claims the pipeline is complete enough that the only
thing missing is an Apple account and a Mac minute — and it says exactly which green
tick, and which later TestFlight screen, would be the first honest evidence that it
does.

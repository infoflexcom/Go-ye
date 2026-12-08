# Installing Go-Ye on Android (pilot)

This is the guide for the person handing a phone to a parish leader. It assumes no
Play Store account, no cable, and an intermittent connection — which is the normal
case for the Phase 5 pilot, not the exception.

Windows is covered separately in `INSTALL_WINDOWS.md`.

---

## Which file do I want?

| File | Who it is for | How it arrives |
|---|---|---|
| `GoYe-<version>-pilot.apk` | **most leaders** — a phone, no Play account | WhatsApp, a direct download link, or a USB cable in the parish office |
| `GoYe-<version>.aab` | the team, for Play **internal testing** | uploaded to Play Console by the release manager only |
| `SHA256SUMS.txt` | whoever is checking the file arrived intact | alongside the APK |

The `.aab` cannot be installed on a phone directly. Play turns it into per-device
APKs. If a leader asks for a file, it is the `.apk`.

Both are built by `.github/workflows/android-release.yml` when a `v*` tag is pushed,
and both are verified before they are published: a debug-signed APK, an APK with no
ARM code, or an APK compiled without a crash-reporting DSN fails the build rather
than reaching a phone (`tools/verify_android_release.py`). See
`docs/PILOT_PLAN.md` for the signing secrets and the keystore backup rule.

---

## What the phone needs

- **Android 7.0 or newer** (API 24 — the Flutter default, see A-2 in
  `docs/ASSUMPTIONS.md`). Older phones are not supported.
- **About 120 MB free.** The APK is roughly 22 MB; the rest is the extracted app
  and the local database.
- **2 GB of RAM is enough.** That is the profile Phase 5.4 tests against; a phone
  with less will run but is not a supported target.

The app works with no signal. Records are saved to the phone and sent when the
connection returns — see "Using it offline" below.

---

## Installing from a file

1. Send the `.apk` to the phone (WhatsApp to yourself, a download link, or a cable).
2. **Open it from the notification**, or from the Files app. Opening it from
   inside WhatsApp sometimes opens a preview instead of the installer.
3. Android will say *"For your security, your phone is not allowed to install
   unknown apps from this source."* Tap **Settings**, then turn on **Allow from
   this source** for the app you opened it from (usually Chrome or Files). This is
   Android's standard warning for any app not from the Play Store; it is not a
   sign that something is wrong with the file.
4. Tap **Install**, then **Open**.
5. If Play Protect offers to scan the app, let it.

### "App not installed"

Almost always one of these:

| Message or behaviour | Cause | Fix |
|---|---|---|
| "App not installed" after a previous install | a different signing key, or a newer version already present | uninstall the old Go-Ye, then install again. **Records not yet sent are lost** — ask them to open the app and wait for the queue badge to reach 0 first. |
| "There was a problem parsing the package" | the file was truncated in transit | compare against `SHA256SUMS.txt`; re-download |
| Installer opens but the button stays greyed out | "Allow from this source" was not granted | repeat step 3 |

---

## Signing in

The app opens on **Sign in**. Leaders use the phone number or email the admin
registered for them.

- If the parish has SMS delivery configured, a code arrives by text.
- If it does not, the admin gives the leader a password. Ask for it in person; do
  not send it over the same WhatsApp thread as the APK.

The first sign-in needs a connection. After that, the app opens even with no
signal, because the session is stored on the device.

---

## Using it offline

This is the part that matters in the field.

- **Registering a convert works with no signal.** The record is saved immediately
  and appears in the list with a small "waiting" mark.
- The badge at the top of the list shows how many records have not reached the
  server yet. **It should reach 0** when the phone finds a connection.
- Nothing is lost by closing the app, turning the phone off, or running out of
  battery. The queue is on disk.
- A record stays waiting until the server accepts it. If the server rejects one —
  usually a field that failed validation — the app says so and keeps the rest.
  That record is the one to look at; everything else still goes.

Two rules for the pilot, and they matter more than they look:

1. **Do not uninstall the app to "start fresh".** An uninstall deletes the queue.
2. **Do not clear app storage** from Android Settings for the same reason.

---

## What the pilot build reports

The app reports crashes to Sentry, with no personal data: an error message, a
stack trace, a screen name, a role, and a random install id. It does not send
names, phone numbers, or anything from the convert records. The scrubber is
tested against exactly that (`apps/mobile_desktop/test/crash_reporting_test.dart`,
`apps/api/src/common/crash-reporting.spec.ts`).

A crash report is queued on the phone if it cannot be sent immediately, so a crash
with no signal still reaches the team on the next connection.

If the team asks a leader to send a log, the phone path is in
`docs/PILOT_PLAN.md`; nothing needs a cable.

---

## Removing the app

Uninstall from Android Settings as usual. **This deletes any records that have not
reached the server.** Check the queue badge is 0 first. The guide says this twice
on purpose.

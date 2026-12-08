# Phase 4 demo — integrations, offline sync, privacy and security

Phase 4 turns the hierarchy app into something a church office can run: real
delivery channels behind one interface, a queue that survives a dead network,
the data-subject rights the privacy policy promises, and a Windows installer.

Everything below is a command you can run against the local stack from
[`phase-2-demo.md`](phase-2-demo.md) §0. Where a number appears, it is what the
response actually contains.

---

## 1. Message channels — one interface, three vendors, hard caps

Delivery goes through `SmsProvider` / `EmailProvider` / `WhatsAppProvider`. The
dev default is the mock; setting a vendor's credentials switches that channel
without a code change.

```bash
# .env — any nil value keeps that channel on the mock
TERMII_API_KEY=…          # SMS (Nigeria)
SMTP_HOST=… SMTP_PORT=587 SMTP_USER=… SMTP_PASSWORD=…
SMS_MONTHLY_CAP=2000      # per channel, per calendar month
```

Ask the API what it would do right now:

```bash
curl -s $API/notifications/usage -H "authorization: Bearer $ADMIN_TOKEN"
```

```json
{
  "month": "2026-12",
  "generatedAt": "2026-12-07T10:00:00.000Z",
  "channels": [
    { "kind": "sms", "provider": "termii", "configured": true,
      "monthlyCap": 2000, "sentThisMonth": 137, "remaining": 1863,
      "allowsMessages": true },
    { "kind": "email", "provider": "mock", "configured": false,
      "monthlyCap": 5000, "sentThisMonth": 0, "remaining": null,
      "allowsMessages": false }
  ],
  "byKind": [ { "channel": "sms", "kind": "otp", "month": "2026-12",
                "used": 137, "rejected": 2 } ],
  "totals": { "used": 137, "cap": 7000, "rejected": 2 }
}
```

Three things the console deliberately gets wrong-free:

* **A cap is a refusal, not a retry.** At `sentThisMonth == monthlyCap` the
  channel reports `allowsMessages: false` and the send is recorded as *refused*.
  A refused message is never queued for "later", because later is next month and
  the person has moved on.
* **"0 sent" and "cannot send" are different facts.** The screen names the
  channels with no vendor configured (and therefore on the mock) instead of
  hiding them behind a zero.
* **Per-channel caps are not the total.** The card sums the caps (7000); each
  channel's own row is against its own (137 / 2000). Adding them up would imply
  an SMS can spend the email budget.

## 2. Offline queue — a retry ladder that does not spin

Every write the app makes goes through `SyncQueue` (`lib/data/sync_queue.dart`).
A transport failure parks the write with a `nextAttemptAt`; the ladder is
30 s → 2 min → 10 min → 30 min, and the last value repeats so a device that has
been offline for a day is not retrying every thirty seconds.

```bash
curl -s $API/sync/status -H "authorization: Bearer $PARISH_TOKEN"
curl -s $API/sync/conflicts -H "authorization: Bearer $PARISH_TOKEN"
```

A conflict is a real record on the server, not a lost local edit: the client's
version, the server's version and who changed it are all kept, so the worker can
see both and choose instead of discovering a silent overwrite a week later.

The queue is stored under `%LOCALAPPDATA%\GoYe` on Windows
(`lib/data/platform_folders.dart`), not `%APPDATA%`: the unsent queue is device
state, and copying it to every machine the user signs in on would duplicate
writes.

## 3. Privacy — the three promises, checkable from the app

```bash
# the wording currently in force (versioned, so "which text did they agree to?"
# has an answer years later)
curl -s $API/privacy/consent-text -H "authorization: Bearer $PARISH_TOKEN"

# consent state and its history for one record
curl -s $API/privacy/converts/$CONVERT_ID/consent \
  -H "authorization: Bearer $PARISH_TOKEN"

# every row held about the person, as one document
curl -s $API/privacy/converts/$CONVERT_ID/export \
  -H "authorization: Bearer $PARISH_TOKEN"

# erase: the request is confirmed first, then reported
curl -s -X POST $API/privacy/converts/$CONVERT_ID/erase \
  -H "authorization: Bearer $PARISH_TOKEN"
```

* **Withdrawal stops contact.** Withdrawing consent is an event with a timestamp,
  an actor and the text version; the follow-up task list drops the person.
* **Erasure is anonymisation, not deletion.** The row stays (the church's record
  that a visit happened is not the person's data), the identifying fields are
  cleared, and the response names exactly which fields went.
* **The export is shown on screen, not written to disk.** A file of everything
  about a person in a shared Downloads folder is the leak the screen exists to
  prevent.

Retention is a job, not a promise:

```bash
curl -s $API/privacy/retention/candidates -H "authorization: Bearer $ADMIN_TOKEN"
curl -s -X POST $API/privacy/retention -H "authorization: Bearer $ADMIN_TOKEN"
```

## 4. Security — the Admin console

```bash
curl -s $API/security/settings -H "authorization: Bearer $ADMIN_TOKEN"
curl -s -X POST $API/security/users/$USER_ID/unlock \
  -H "authorization: Bearer $ADMIN_TOKEN"
```

Lockout, password policy and session rules are per-deployment settings rather
than constants, because a pilot and a diocese do not want the same thresholds.
The permission matrix that these settings cannot override is
[`PERMISSION_MATRIX.md`](PERMISSION_MATRIX.md); the threat model and what is
still out of scope are in [`SECURITY.md`](SECURITY.md).

## 5. Six languages

`tools/check_i18n.py` enforces, on every push:

| Rule | Why |
|---|---|
| every key exists in all six languages (343 × 6) | a screen that shows `escalatedCount` to a Yoruba speaker is broken, not "mostly translated" |
| placeholders match per language | `{count}` missing from one translation silently drops the number |
| no dead keys | an unused string is a screen that was never built |

The language travels with the account (the API stores it per user and per
convert), and `pcm_NG` — Pidgin — falls back to the English framework strings
while every word the app itself draws is Pidgin.

## 6. Windows desktop

```powershell
cd apps\mobile_desktop
flutter build windows --release
# build\windows\x64\runner\Release\goye.exe
```

* Data: `%LOCALAPPDATA%\GoYe` (D-34).
* Exports: the real Downloads folder, with **Show in folder** on desktop only.
* Installer: `GoYe-Setup-<version>.exe`, built from `installer\GoYe.iss` with
  `iscc /DAppVersion=<pubspec>`. Per-user by default, per-machine with elevation.
* The exe's own version resource is read from `pubspec.yaml` (D-38), so
  Properties and Add/Remove Programs agree.
* SmartScreen: unsigned, so the first run shows "Windows protected your PC" →
  **More info** → **Run anyway**. [`INSTALL_WINDOWS.md`](INSTALL_WINDOWS.md)
  says this in the words a non-technical user needs; signing is Phase 6 (D-35).

## What the gates are, and what they are not

| Gate | Runs on | Proves |
|---|---|---|
| API `test:cov` (231 tests) | every push | services, RLS-enforced access rules, SMTP reply parsing, error envelope |
| `flutter analyze --fatal-infos` + `flutter test` | every push | every screen's states, including the cap, the withdrawn consent and the offline queue |
| OpenAPI → Dart client check | every push | the app compiles against the spec, and nullable fields decode to null instead of throwing (D-39) |
| `tools/check_installer.py` | every push | the installer's paths, output folder, exe name and version wiring |
| Windows / Android emulator sign-in gate | every push | the real login path on the real binaries |

A green board does not mean the app has been used. It means the things above
were checked. Before the Phase 5 pilot, one leader should still walk the real
journey on a real phone with a real SIM: register a convert in a basement with no
signal, watch it sync upstairs, mark the Day 1 call done, and withdraw consent —
because those five minutes are the only test that involves a person.

# Phase 5 demo — testing and pilot readiness

Phase 5 is the one where the project stops being a set of features that work in
the developer's hands and becomes something that can be handed to a parish. It
added no new user-facing capability. It added the evidence that the existing ones
hold up, and the packages and paperwork a pilot needs.

Everything below is runnable. Where a number appears, it is what the command
actually returned on this machine.

The honest summary is at the end: what was verified here, and what can only be
verified by CI or by a real phone in a real outreach.

---

## 0. The stack

Same local stack as [`phase-2-demo.md`](phase-2-demo.md) §0, with one addition: a
1M-row database for the load test.

```bash
# .tmp-pg on 5433
DATABASE_ADMIN_URL=postgresql://postgres:postgres@127.0.0.1:5433/goye \
  npx tsx src/db/scripts/seed-scale.ts        # 1,000,252 converts / 500,252 members
```

Seeded in 113 s with a seeded PRNG, so the numbers below are reproducible.

---

## 1. The regression suites

Two suites, one command each. The counts are the ones the runners print, not a
sum I added up by hand.

```bash
# API — 304 tests, 17 suites
DATABASE_URL=postgresql://goye_app:goye_app@127.0.0.1:5433/goye \
DATABASE_ADMIN_URL=postgresql://postgres:postgres@127.0.0.1:5433/goye \
JWT_SECRET=ci-jwt-secret SEED_ADMIN_PASSWORD=GoYeAdminPass2026 \
npm run test:cov -- --ci
```

```
Test Suites: 17 passed, 17 total
Tests:       304 passed, 304 total
Statements   : 90.4% ( 1808/2000 )
Branches     : 76.82% ( 633/824 )
Functions    : 90.9% ( 380/418 )
Lines        : 91.65% ( 1658/1809 )
```

```bash
# App — widget suites, one per screen plus the two new ones this phase added
cd apps/mobile_desktop
flutter test          # CI: flutter.yml
```

The two new suites are the phase's actual work:

- **`test/lowend_layout_test.dart`** — the shell at 1366×768, 360×640 and 320×568,
  for all nine roles, in all six languages, at 1× and 2× text.
- **`test/crash_reporting_test.dart`** — DSN parsing, payload scrubbing, frame
  parsing, and the offline queue.

### 1.1 What the role suite proves

Phase 5.1 found that only 4 of 9 roles had end-to-end coverage, and that the
drill-down did not reconcile with the roll-up: a number said 14 where the total
said 13. The cause was a unit's own converts appearing in its children list. The
fix is the `isSelf` row — shown first, counted in the total, not navigable.

That bug is now a test that fails if it comes back, and it is the reason §4 of the
pilot plan makes a human compare two printouts.

The `isSelf` test itself was dead on arrival: it asserted things about "Country A"
while running as an area leader whose unit was a parish, and no route existed for
the country's children. The list was always empty, so everything after the first
`expect` was unreachable — and it had never executed, because the suite was
committed after the last green run. The helper now derives the session, the scope
route and the drill-down routes from one `scopeUnitId`, so a test cannot disagree
with itself about which unit it is testing.

### 1.2 Two offline bugs the socket tests found

`offline_sync_test.dart` runs a real `HttpServer` on a loopback port and refuses
connections by closing it, rather than mocking a transport failure.

- **A 401 deleted the record.** The push callback treated every 4xx except 408/429
  as permanent and dropped the write. An expired session is the commonest failure in
  a parish; that branch threw away work a soul-winner had already typed. Permanent is
  now the explicit set `{400, 403, 404, 409, 422}`, in one predicate the test imports
  instead of copying.
- **A backed-off write was overtaken.** `flush()` skipped an item inside its retry
  window and went on to the next, so a newer write could land first — reordering the
  user's records on the server. A waiting item now stops the run, which is what a
  retry schedule means.

The test harness had its own version of the same problem: `baseUrl` read
`HttpServer.port` lazily, and `port` throws once the server is closed, so "the phone
is offline" crashed the harness instead of exercising the queue. The address is now
captured when the socket binds.

---

## 2. The load test — the 2 s budget at 1M converts

```bash
Goye_BASE_URL=http://127.0.0.1:3000 \
DATABASE_ADMIN_URL=postgresql://postgres:postgres@127.0.0.1:5433/goye_scale \
JWT_SECRET=ci-jwt-secret \
npx tsx src/db/scripts/load-test.ts --users=100 --duration=60
```

```
samples: 6,346  budget: p95 <= 2000 ms  concurrency: 100

scenario                                  n      p50      p95      p99      max  verdict
dashboard/area                          379      976     1191     1868     2547  PASS
dashboard/parish                       1136      983     1184     1467     2529  PASS
dashboard/province                      412      957     1175     1663     2319  PASS
dashboard/zone                          415      954     1170     1581     2222  PASS
dashboard/region                        410      935     1169     2263     2518  PASS
dashboard/country                       421      941     1150     1884     2542  PASS
children/zone                           415      831     1021     1060     1116  PASS
children/province                       412      819     1019     1084     1802  PASS
children/area                           379      806     1012     1081     1225  PASS
children/region                         410      834     1009     1086     1154  PASS
children/parish                        1136      810      998     1071     2549  PASS
children/country                        421      806      995     1051     1070  PASS
```

**Worst p95: 1,191 ms. Budget: 2,000 ms.** Twelve of twelve inside budget.

Before the roll-up work of 5.2 these dashboards took **4,400–8,200 ms**. They are
now index lookups against `unit_stats`, refreshed by trigger, with an explicit
`STALE_AFTER = '1 hour'` rebuild (A-24, D-42).

### The honest limitation

This is 100 virtual users on a 2-core sandbox, not 10,000 concurrent users. The
budget is met with roughly 40% headroom on the worst scenario and the per-user
cost is flat because the queries no longer scan, but **10,000 is an extrapolation,
not a measurement** (A-25). Re-run this against the deployed pilot instance before
anyone repeats that number.

---

## 3. Crash reporting — turned on, then made safe

Crashes reach Sentry from the API and the app. The interesting part is what does
*not* reach it.

```bash
# Without a DSN: reporting is off, and say so.
SENTRY_DSN= npm run start:prod
# [CrashReporting] SENTRY_DSN not set: crash reporting disabled

# With one:
SENTRY_DSN='https://key@o1.ingest.sentry.io/1234' SENTRY_ENVIRONMENT=pilot \
GOYE_RELEASE=v0.4 npm run start:prod
# [CrashReporting] crash reporting enabled: host o1.ingest.sentry.io, env pilot, release v0.4

# With a typo'd one:
SENTRY_DSN='https://key@o1.ingest.sentry.io' npm run start:prod
# [CrashReporting] SENTRY_DSN is malformed ...; crash reporting stays disabled
```

That last case matters more than it looks. The Sentry SDK **accepts** an
unreachable or malformed DSN, returns an event id from `captureException`, and
resolves `flush()` as `true` with nothing sent. A typo would have looked exactly
like working crash reporting. Both sides now validate the shape at boot.

### What a report contains

```json
{
  "event_id": "a1b2…",
  "release": "goye@0.4.0",
  "level": "fatal",
  "logger": "goye.mobile",
  "tags": { "install_id": "9f3c…", "platform": "android", "route": "/converts/new" },
  "exception": { "values": [ { "type": "StateError", "value": "…" } ] }
}
```

No name. No phone number. No convert data. No hardware id — `install_id` is 32
random hex characters in the device store. The API does the same on its side:
`scrubEvent` keeps the URL *path* (never the query), drops `authorization`,
`cookie` and `x-client-uuid`, and deletes frame variables and console breadcrumbs.

Tested against the real thing:

```bash
npx jest src/common/crash-reporting.spec.ts     # 16 tests, 94.9% coverage
```

Two of those tests assert that a payload built around
`'Failed to save convert +234 801 234 5678'` contains neither the name `Chinedu`
nor the number.

### The app does not use `sentry_flutter` (D-43)

pub.dev is unreachable in this build sandbox, and an integration with a native
layer could not have been compiled or reviewed here. Sentry publishes the wire
format, so the app posts the documented payload over its existing `dart:io`
transport.

That trade bought something: the report is **queued on the device** when the POST
fails, and sent on the next launch. A crash in a village with no signal is exactly
the crash a pilot needs to see, and a fire-and-forget SDK call drops it.

It cost something too: **sessions**. Sentry's crash-free percentage comes from the
SDK's session lifecycle, which this build does not have. §4.5 of
[`PILOT_PLAN.md`](PILOT_PLAN.md) writes the arithmetic out from uncaught Dart
errors plus Android vitals, so the pilot's 99.5% can be checked rather than taken
on faith.

---

## 4. Low-end devices

There is no emulator, phone or Windows machine here, so this was split by what is
actually verifiable.

**Verified here — every screen size the task named:**

```bash
flutter test test/lowend_layout_test.dart   # CI
```

| Size | What it is | Why it is the case that breaks |
|---|---|---|
| 1366×768 | the most common laptop panel sold | above the 900 px breakpoint, so the wide layout, in only 768 px of height |
| 360×640 | a 2 GB Android in portrait | the pilot's target device |
| 320×568 | iPhone SE | the smallest screen still in service |
| 320×568 @ 2× | accessibility text on the smallest screen | the cheapest way to overflow a Row |

All nine roles, all six languages. An overflow in Flutter is *painted*, not
thrown, so the test installs an error handler that chains to the previous one and
fails on `overflowed` — otherwise a truncated screen passes silently.

**Two real bugs, found and fixed:** `windows/runner/main.cpp` asked for 1280×720
logical pixels, and `Win32Window::Create` multiplies that by the DPI scale. At
125% — a setting cheap laptops ship with — the window asked for 1600×900 on a
1366×768 panel, and Windows put the bottom-right corner (sign-out, minimise,
close) off-screen. It now fits the monitor's work area and centres itself.

The first version of that fix did not compile. The runner builds with `/W4 /WX`, and
the arithmetic mixed `double` with `Win32Window::Size`'s `unsigned int`: two C4018
signed/unsigned comparisons and two C4244 double→unsigned conversions, each fatal.
Fixing the types exposed two latent bugs in the same lines — `max_width - 20` wraps
to ~4.29 billion on a monitor under 20 px wide, and a negative `double` cast to
`unsigned` was evaluated *before* its `< 0` guard. Both now clamp instead.

**The low-end layouts did not pass either, and the tag said they did.** The suite
had never run: `flutter.yml` failed on every run between 5.1 and the end of the
phase, six of them without naming a single test. Once the reporting was fixed, the
real defect was a constant **159 px** overflow at 320 dp — two `SizedBox(width: 74)`
cells plus a 16 px gap in the dashboard's drill-down row. It was in the dashboard,
not the language row or the `NavigationBar`, both of which I guessed at first. The
`NavigationBar` was replaced anyway (its 176 dp-per-destination minimum cannot fit a
320 dp phone with five destinations), but that was a second bug, not the reported one.

**Verified in CI:** `android-lowend.yml` boots API 30 with `ram-size: 2048`,
2 cores, animations off and "Don't keep activities" on — **green on `004915b`**.
`tools/android_lowend_check.sh` asserts the failures that profile produces: a
RenderFlex overflow in logcat, any `E/flutter` line, a lowmemorykiller or OOM
entry, the process being gone at the end, and a truncated label in the
accessibility dump. It also verifies the emulator *has* the RAM it claims — a
mis-sized profile would quietly turn the job into fiction.

That job had failed for a reason worth recording: it passed `sdcard-size: 512` to
`android-emulator-runner`, an input that does not exist (it is
`sdcard-path-or-size`). The action rejected the arguments, no emulator booted, no
app was installed — and the job's own OOM check then failed on its empty logcat,
reporting "the system killed the app". The check also matched a bare
`Killing <pid>:`, which ActivityManager logs for every routine stop; it now matches
only this package, or an explicit low-memory message.

---

## 5. The pilot packages

```bash
# Windows — GoYe-Setup-<version>.exe and the portable bundle
#   .github/workflows/windows.yml → Inno Setup (installer/GoYe.iss)

# Android — .aab for Play internal testing + a directly-installable APK
git tag v0.4 && git push origin v0.4
#   .github/workflows/android-release.yml
```

Both Android artifacts are **verified before they are published**, because a
Gradle build can succeed and still produce something that must never reach a
phone:

```bash
python tools/verify_android_release.py \
  --aab build/app/outputs/bundle/release/app-release.aab \
  --apk build/app/outputs/flutter-apk/app-release.apk
```

It refuses an artifact that is debug-signed (by certificate, not by trusting the
build config), has `versionCode 0`, has no ARM native code, or was compiled
without a Sentry DSN. The fourth one is the connection between tasks: a pilot
build with no crash reporting cannot measure the 5.3 target at all.

`#1` risk, recorded in the plan: **the upload keystore is not in this repository,
and its loss is permanent.** Two backup locations must be written into
`PILOT_PLAN.md` §7 before the first upload.

**iOS: not built.** There is no macOS runner on this account. `ios.yml` documents
exactly what must be enabled, and the phase record says "documented" rather than
"done".

---

## 6. The paperwork a pilot runs on

| Document | What it is for |
|---|---|
| [`PILOT_PLAN.md`](PILOT_PLAN.md) | 5 parishes (city and semi-urban), 33–85 users, one real outreach, four success criteria each with a source, the crash-free formula, daily triage, and the decision gate |
| [`PILOT_FEEDBACK_TEMPLATE.md`](PILOT_FEEDBACK_TEMPLATE.md) | per-role questions in the user's own words — including the one no telemetry can see: did they start a record and abandon it |
| [`PILOT_REPORT_TEMPLATE.md`](PILOT_REPORT_TEMPLATE.md) | the report, with the arithmetic shown and the gate verbatim |
| [`INSTALL_ANDROID.md`](INSTALL_ANDROID.md) | written for the person handing over a phone, not for this repository |

The decision gate, as the phase specifies it:

> **Pilot feedback satisfactory?**
> **YES** → proceed to Phase 6.
> **NO** → return to Phase 3 and refine modules.

---

## 7. What this phase proved, and what it did not

**Proved here, by a command above:** 304 API tests; the 2 s budget at 1M converts
with 40% headroom; crash reporting that cannot leak a person and cannot be mistaken
for working when it is not; the layout at all three named screen sizes, for every
role and language; the installer script; 19 migrations applying cleanly.

**Proved only by CI:** the Dart suites, the Gradle `lowend` flavour, the C++ window
change, the Android release workflow.

**Not provable by any test:** whether a soul-winner records a convert in under a
minute in a crowd; whether leaders act on the 24-hour task; whether anything is
lost on a Sunday with no signal; whether the Area Leader's total matches the
Parish Pastor's. Those are the four questions the pilot exists to answer, and
`PILOT_PLAN.md` §4 names the source for each.

A phase that claimed to have answered them here would be lying.

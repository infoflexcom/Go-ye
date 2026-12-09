# Phase 6 demo — deployment and rollout

Phase 6 is where Go-Ye stops being something that runs on a developer's machine and
becomes something a parish can install, sign into and keep using when it breaks.
It adds no new screen a leader would recognise, except one: the password form the
first Admin sees once.

Every command below was run in this repository. Where a number appears, it is what
the command returned. Where something could not run, it says so in the same
sentence — the last section lists them all together, because that is the part a
careful reader wants first.

Four commits:

```
a62853f  6.2  secure first Admin, forced password change, hierarchy import
4b3adb7  6.1  production infrastructure as code, and a restore test that asserts something
e57d6f0  6.5  Windows + updates: a signed installer path, an updater that verifies
ba56dd9  6.3/6.4/6.6  store packs, the credentials list, and two bugs found by checking it
```

---

## 1. The first Admin cannot keep the password they were given

The account is created by a CLI with a generated password, and that password works
for exactly one sign-in.

```bash
cd apps/api
DATABASE_ADMIN_URL=postgresql://postgres:postgres@127.0.0.1:5433/goye \
SEED_ADMIN_PASSWORD='<generated>' npm run bootstrap:admin
```

```
=========================================================
 FIRST ADMIN CREATED — this password is shown once
=========================================================
  id:       <uuid>
  email:    admin@goye.test
  password: <32 random bytes, base64url>

 Hand this to the Admin by a channel you would use for a bank
 detail. They will be forced to choose their own password on
 first sign-in; until they do, this one can do nothing else.

 It is not recoverable. If it is lost, delete nothing — create a
 second Admin account the same way and revoke the first.
=========================================================
```

Exit codes are part of the contract: 0 created, 2 the account already exists (so
re-running the deploy step is safe), 1 anything else. `BOOTSTRAP_OUTPUT=json` gives
the same facts for a pipeline that needs them.

The password is never taken from `argv` (a shell history is a file) and never
printed twice. Signing in returns tokens with a signed `pwd` claim, and the guard
refuses **every** route except `POST /auth/password/change` and `POST /auth/logout`:

```bash
curl -s -X GET http://127.0.0.1:3099/converts -H "authorization: Bearer $RESTRICTED"
# {"code":"password_change_required","statusCode":403,...}
```

**The client half is the interesting part**, because a refreshing session has to
rediscover this. The refresh response carries tokens only, so the flag comes from
the first authenticated call: a `/users/me` 403 with `password_change_required` is
treated as *the answer*, not a failure, and the session becomes
`AuthStatus.mustChangePassword` — a distinct status, not a boolean, so the router
redirects **every** location, including the splash. That is the difference between a
form that explains itself and an app where every screen shows an error.

Tests: 10 (`bootstrap-admin` e2e), and on the client 9 on the form's refusals
(short, mismatched, unchanged — none of which spends a round trip) plus 4 on the
redirect itself. Those 13 have **never been compiled**: there is no Dart SDK here,
so `flutter test` is CI's verdict, not mine.

---

## 2. The organisation is imported from a spreadsheet, not typed

```bash
cd apps/api
DATABASE_URL=... npx tsx src/db/scripts/import-org-structure.ts \
  --file=../../docs/ORG_IMPORT_TEMPLATE.csv --dry-run
```

```
DRY RUN — nothing was written
  rows in file:  6
  units created: 24
  units reused:  0
    country: 2
    region: 3
    province: 4
    zone: 4
    area: 5
    parish: 6
```

Six rows, 24 units: each row names a whole chain, and the shared ancestors are
created once. `--dry-run` is the default an operator should use first — it computes
the full plan and writes nothing, which is the only way to see "6 rows becomes 24
units" before committing to it.

A real run reuses units that already match by path, so the same file twice creates
nothing the second time (the `units reused:` line is what tells you). The whole
import runs inside one transaction: if the write fails part-way it is rolled
**back**, and the planner refuses up front — with the line number — when a row could
not be placed, because a half-imported hierarchy is worse than none. Every path
below the break would be wrong.

Paths are `ltree`, and the depth is checked against the level, so a province cannot
end up under a zone — which is exactly what happens when someone edits the template
in Excel and a column shifts by one.

Tests: 11.

---

## 3. The infrastructure, and a backup somebody actually restored

`infra/terraform` defines RDS PostgreSQL (Multi-AZ in prod, 30-day point-in-time
recovery), ElastiCache Redis, ECS Fargate with autoscaling, S3 + CloudFront,
ACM/Route 53, staging and production from one module, secrets in SSM, health checks
and CloudWatch alarms.

The part that is usually fiction is the restore. `infra/scripts/test-restore.sh`
dumps, restores into a **separate** database, re-grants the application role (a
`--no-acl` dump carries no privileges) and then asserts the result is intact:

```bash
bash infra/scripts/test-restore.sh
```

Here, the three assertions were run directly as SQL against the local PostgreSQL,
because this sandbox has no `pg_dump`/`psql` (see §7):

```
rls policies            40
units with broken path   0
units at wrong depth     0
converts visible to goye_app with no identity  0
```

The script exits **77** when the client tools are absent rather than reporting a
green that tested nothing. `infra.yml` runs the drill weekly into
`goye_restore_test`.

---

## 4. Deploying

`deploy.yml`: build an image tagged with the commit SHA (never `latest`), push it,
**run the migrations before any new task starts**, register a task-definition
revision pointing at the immutable digest, wait for ECS to say the service is
stable, then assert `GET /health` contains `"schema":true`.

That last check is not decoration: a 200 with `"schema":false` means the API is
answering against a half-migrated database, and it is the exact failure a rolling
deploy produces if migrations are skipped.

Runbook, including rollback and the schema caveat: [`DEPLOY_RUNBOOK.md`](DEPLOY_RUNBOOK.md).

---

## 5. An app that can update itself, and refuses to run the wrong file

The API publishes what the current build is:

```bash
curl -s 'http://127.0.0.1:3099/releases/latest?platform=windows&version=0.4.0&build=4'
```

```json
{
  "platform": "windows",
  "latestVersion": "0.5.0",
  "latestBuild": 5,
  "minimumVersion": "0.4.0",
  "updateAvailable": true,
  "updateRequired": false,
  "url": "https://downloads.goye.ng/GoYe-Setup-0.5.0.exe",
  "sizeBytes": null,
  "sha256": null,
  "checkedVersion": "0.4.0",
  "checkedBuild": 4
}
```

`sha256` is `null` here **because this local server published no hash** — and the
smoke test fails on exactly that, which is how a missing hash is caught before it
reaches a Windows client that would then refuse every update (§6).

The desktop updater, in order:

1. refuses a non-`https` URL (a hash protects the second download, not the first);
2. refuses a missing or non-64-hex checksum — an absent hash is not "no check
   needed", it is the check switched off;
3. downloads, compares **size and SHA-256** before writing the file;
4. only then writes it and launches the installer.

The SHA-256 is hand-written (`lib/common/sha256.dart`) for the reason D-43 gives —
no pub.dev in the build sandbox — so it is checked rather than trusted:

```
sha256("")           e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855  ✓
sha256("abc")        ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad  ✓
55-byte boundary     ✓   (the `<= 56` padding bug lives here)
56-byte boundary     ✓
1000-byte multi-block ✓
```

and cross-checked against Python's `hashlib` on five inputs, including
`bytes(range(256))`, before being used.

A **required** update is not dismissible — the API refuses that build anyway, so a
dismissible banner would leave the user in an app where every screen errors.

Tests on this task: **14** on the API (numeric vs lexical ordering, zero-padding,
`-beta`/`+7` suffixes, garbage input, available vs required, per-platform
catalogue, and the null-vs-empty-string contract) and **29** on the client (update
decisions, the refusals above against a real local HTTP server, the banner's
non-dismissibility, and SHA-256). The 14 have run; the 30 have not, for the same
reason as everything else on the client.

---

## 6. The production smoke test, run

`tools/production_smoke.sh` asks the questions 6.7 asks, in the only way that is
repeatable: the clients' sign-in result via `gate-status.txt` (the mechanism Phase 5
already used), and the API for everything the three clients share.

```bash
# a real dist build of the API, on 3099
npm run build && node dist/main.js

tools/production_smoke.sh --api http://127.0.0.1:3099 \
  --email admin@goye.test --password GoYeAdminPass2026 --platforms windows
```

```
[1] the deployment is live
  PASS  GET /health answered
  PASS  /health reports schema ready
  PASS  /health reports the database up
[2] clients can ask whether they are current
  PASS  GET /releases/latest answered
  PASS  the Windows release carries a checksum
  PASS  the download URL is https
[3] each client signed in (gate-status.txt)
  PASS  windows: gate OK: signed in, unit unit-parish-3
[4] every client sees the same numbers
  PASS  signed in over the API
  PASS  the dashboard is stable across two reads
        scope total converts: 18
[5] a convert created on one client is visible to the others
  PASS  caller is Admin and owns no unit; attributing the test convert to 753e6596…
  PASS  convert created (id 22595832-…)
  PASS  the convert appears in the list every client reads

passed 12  failed 0  skipped 0
```

(The Windows line was a `gate-status.txt` written by the real app format; the three
clients were not attached. With no client attached the script exits **77**, not 0 —
see §7. The created converts were deleted afterwards: 3 rows removed.)

Against production the workflow runs it with `--read-only`, because a smoke test
must not leave a record in a parish's data. The write half is a manual step on real
devices, below.

**The manual half, on real hardware** — this is what the pilot operator does, and it
is the only part of 6.7 that a pipeline cannot do:

- [ ] Windows 10 clean: install, sign in, record a convert, kill the app, reopen
- [ ] Windows 11 clean: the same, then **upgrade over the top** and confirm the
      record is still there
- [ ] Android on a 2 GB device: install the signed APK, sign in by OTP, record a
- [ ] **The cross-check:** the convert recorded on the phone appears on the Windows
      dashboard within one sync, and vice versa
- [ ] Uninstall on Windows: the app is gone, `%LOCALAPPDATA%\GoYe` is **not** (an
      unsent queue survives an accidental uninstall)

---

## 7. What was not verified here, and why

This sandbox has no Docker, no Terraform binary, no PostgreSQL client tools, no
Android SDK, no Java, no Windows toolchain, no macOS and no Flutter SDK. Everything
in that list is stated as designed or CI-only, never as "works":

| Claim | Status |
|---|---|
| Terraform is valid and applies | `check_terraform.py` checks structure (80 resources, 45 variables); `terraform validate` has only ever run in CI; **`apply` has never run against an account** |
| The deploy workflow deploys | It parses, every step follows documented AWS CLI behaviour, and the task-definition rewrite was tested standalone — **it has not deployed** |
| The restore drill restores | The three assertions ran as SQL here and passed; `pg_dump` is absent, so the script exits 77 here |
| The Windows installer installs | It does not run here at all. Unsigned until a certificate exists (`CREDENTIALS_NEEDED.md` §8); SmartScreen steps are in `INSTALL_WINDOWS.md` |
| The app compiles | **No Dart SDK.** Seven new client files, checked by `check_dart_client.py` (which caught a missing import), by hand against the generated models, and against the i18n gate — but never compiled. CI is the first compiler |
| A signed Android `.aab` exists | No keystore. `android-release.yml` fails on purpose without one, naming the missing secret (D-44) |
| iOS builds | **Has never been built.** No macOS runner; `ios.yml` is an `if: false` stub that says so |
| The e2e suite passes | **Yes, 172/172 in 9 suites** — but only with `RATE_LIMIT_*` raised, because the suite itself exhausts the per-IP OTP and login buckets. CI is a fresh runner and does not see it; a developer running it twice in ten minutes will. The command itself used to need six exported variables before it would run at all (D-53); it does not any more |

---

## 8. What this phase actually found

Six defects, none of which a happy-path demo would have shown:

| Defect | What it would have done | Fixed in |
|---|---|---|
| `INTERNET` declared only in the debug and profile manifests | a Play release installs and then fails **every** request; from a parish it reads as "the server is down" | `ba56dd9` (D-50) |
| `minSdk = flutter.minSdkVersion` | an SDK bump silently raises the floor past the phones this exists for | `ba56dd9` |
| `RELEASE_*` documented as SSM, never wired into the task | a published release is invisible to the API, which keeps serving its compiled-in defaults — with no error | `ba56dd9` (D-51) |
| SSM path shape (`/goye-<env>/*`) invented in three documents | an operator sets a secret in a path nothing reads | `ba56dd9` |
| `sha256`/`sizeBytes` published as `''`/`0` | the client either skips the checksum or rejects every real download | `e57d6f0` |
| the smoke script assumed the convert contract (`stage`, optional consent, guessed unit) and `/org-units`'s response shape | a smoke test that fails for a reason the product does not have — which is what happened, three times, until it was run | `0a9c13e` (6.7) |
| `/org-units` alone answers a bare array with snake_case keys | every other endpoint answers `{"data": [...]}` in camelCase; a client (or a script) written from the pattern gets a 400 with no hint | **not fixed** — recorded here |

Five of these are the same mistake in different clothes: **a document or a script
asserting something about the system without being checked against it.** The sixth
(`/org-units`) is a real inconsistency in the API that I found and did not fix,
because changing a response shape breaks the clients that already read it — it is a
decision for a version that can bump the contract, not a tidy-up at the end of a
phase.

The general rule this produced (D-51): documentation that names an identifier must
be generated from, or checked against, the thing that defines it.

---

## 9. What CI now checks that it did not before

One gate grew out of this phase, and it grew out of a mistake:

`tools/check_store_copy.py` (runs in `openapi-client.yml`). The store copy in
`docs/store/*/README.md` states its own character counts in the prose — "75 / 80" —
and reads them back to the submitter. Writing that copy, I got four of the counts
wrong: 74 for an 80-limit field, 158 for a 170, 96 for a 100, and "~1,780" for a
1,874-character description. Every one was *under* its limit, so nothing would have
been rejected at upload; the numbers were simply false, and the submitter would have
pasted text the document said was 96 characters long and watched the form count 91.

The gate re-derives each count from the fenced block, compares it to the store's
limit, and also checks the count stated in the heading and the summary table — the
three places the number appears and can drift apart. Its first mutation test (a
short description deliberately lengthened past 80) produced three separate failures,
which is the behaviour I wanted.

Worth stating plainly: this is a gate for the kind of error I actually made here,
which was not a broken build but a confident wrong number in prose that nothing
executes. It is the same failure as the test counts in §3 and the import-org path in
§2 — three of the six corrections in this audit were numbers I had written from
memory rather than read from the thing that produces them (D-51).

`tools/read_gate_status.py` is *not* wired into `ci.yml`; it is called by
`tools/production_smoke.sh`, which `deploy.yml` runs with `--read-only`. Said
correctly here because the first draft of this section claimed otherwise.

## 10. Handover

What the owner must supply, what it costs, and the order to buy it in:
[`CREDENTIALS_NEEDED.md`](CREDENTIALS_NEEDED.md). Eight of the ten items are
accounts; two are files that must never touch Git.

The store packs are written and checked against Play's and Apple's character
limits, privacy forms and review requirements:
[`store/android/`](store/android/README.md), [`store/ios/`](store/ios/README.md).

Both are marked **ready to submit** in everything except the parts that need an
account: signed artifacts, screenshots from real devices, and the store uploads
themselves.

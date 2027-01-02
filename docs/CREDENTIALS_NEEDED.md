# Credentials the owner must supply

**Read this if you are the human who owns Go-Ye and nothing here is set up yet.**

Everything in this repository that can be built without you, has been: the API, the
three clients, the infrastructure definitions, the store listing copy, the org-import
tool and the test suites. What is left needs an account with a payment method, a
legal identity, or a file that must be kept away from source control forever. No
agent, and no contractor without your signature, can obtain any of them.

This file is a checklist. Every row says **what it is for**, **where it goes** and
**what happens meanwhile** — because "not set" is not a neutral state: some things
fail loudly, and a few fail *quietly*, which is worse.

Last verified against the repository: **commit `e57d6f0`** (Phase 6.5). If the
workflow names below have changed, trust `.github/workflows/*.yml` and
`apps/api/.env.example` over this document, and fix the document.

---

## 1. Read this first: three rules

1. **Nothing in this list ever goes into Git.** Not into a `.tf` file, not into
   `.env.example`, not into a commit message, not into a screenshot in a demo.
   Everything below goes into either GitHub **Actions secrets**
   (*Settings → Secrets and variables → Actions*) or AWS **SSM Parameter Store**
   (`/goye-staging/*` and `/goye-prod/*`, created by the terraform stack).
2. **Two things can never be replaced, only reissued at a cost.**
   The **Android upload keystore** (lose it and the app can never be updated on
   Play under the same listing — you publish a new app and lose every install) and
   the **Apple distribution certificate**. Back both up somewhere a person can
   reach after a laptop dies, and write down where in your own records.
3. **The three things that make the app usable to real people — SMS, the domain and
   the store accounts — are the long-lead items.** Accounts and verification take
   days to weeks. Start them before the code needs them.

---

## 2. Status at a glance

| # | What | Needed for | Bleeding without it? |
|---|---|---|---|
| 1 | Domain name (`goye.ng`) + DNS access | API, downloads, privacy-policy URL | **Blocks 6.1 deployment and both store listings** |
| 2 | AWS account + deploy role | 6.1 staging/prod | Blocks deployment (nothing hosted) |
| 3 | SMS provider account (Termii or Twilio) | OTP login for every non-Admin user | **Login is mocked — codes print to the log, nobody can sign in off a real phone** |
| 4 | Google Play Developer account ($25, one-off) | 6.3 Android | Blocks Play; the pilot APK path still works |
| 5 | Android upload keystore | 6.3 signed AAB | `android-release.yml` **fails on purpose** (D-44) |
| 6 | Apple Developer Program ($99/yr) | 6.4 iOS | Blocks iOS entirely |
| 7 | Windows code-signing certificate | 6.5 installer | Installer is unsigned; SmartScreen warns (documented) |
| 8 | Sentry account (free tier is enough) | Crash reporting, 5.3 | Crashes are silent in the field |
| 9 | WhatsApp / push / email provider keys | Optional channels | Mocked; in-app queue still works |
| 10 | Reviewer demo account | Store review (6.3, 6.4) | Review is rejected |

---

## 3. Domain and DNS — start here

**What you buy.** One domain, e.g. `goye.ng`. `.ng` is administered by NiRA through
accredited registrars; `goye.com.ng` is cheaper and equally acceptable. Cloudflare
as the DNS host is the easy path and works with the terraform in `infra/`.

**Where it goes.**

| Name | Points at | Set by |
|---|---|---|
| `api.goye.ng` | the production API (ALB) | terraform `infra/terraform` → `outputs.tf` |
| `api.staging.goye.ng` | the staging API | same, staging env |
| `downloads.goye.ng` | the Windows installer bucket/CDN | same |
| `goye.ng` (root) | the privacy policy / landing page | you, once 6.3/6.4 need a URL |

`SMOKE_EMAIL` / `SMOKE_PASSWORD` are a **normal, non-Admin** account (a parish
leader) used by the post-deploy smoke test. Non-Admin on purpose: an Admin bypasses
RLS, so a smoke test signed in as Admin proves the API answers but not that the
policies scoping a real leader's data still work. Create it on staging, and the same
one on production, with a password that is not reused anywhere.

**What it unblocks.** Every `https://` URL the clients verify. The desktop updater
**refuses a non-`https` download** (D-49) — that is not a preference, it is a
man-in-the-middle guard — so without TLS on a real hostname the Windows updater
cannot work at all. It also gives the stores a privacy-policy URL, which both
require before a listing can be submitted.

**Until then.** `docs/PRIVACY_POLICY.md` exists and can be served from anywhere; the
client defaults to `http://localhost:3099` through `--dart-define=GOYE_API_URL`, so
development and CI are unaffected.

---

## 4. AWS — hosting, database, backups

**What you create.** An AWS account, and an IAM role that GitHub Actions may assume
via OIDC. Create it once by hand; everything after that is terraform.

**Where it goes.**

| Item | Kind | Where |
|---|---|---|
| `AWS_DEPLOY_ROLE_ARN` | repo secret | GitHub → Actions secrets |
| `AWS_ACCOUNT_READY` | repo **variable** (not a secret) | GitHub → Actions variables |

`AWS_ACCOUNT_READY=true` is what switches on the `Plan` job in `infra.yml`. Until
it is set, that job is skipped with a `::notice::` rather than failing on
"credentials could not be loaded" — there is nothing to plan against, and a red X
that means "no account" trains people to ignore the workflow. Set it in the same
breath as the role ARN.
| `AWS_REGION` | repo secret (e.g. `eu-west-1`) | GitHub → Actions secrets |
| `DATABASE_ADMIN_URL` | repo **environment** secret (`staging`, `production`) | GitHub → Environments |
| `SLACK_WEBHOOK_URL` | repo secret (optional) | GitHub → Actions secrets |
| `SMOKE_EMAIL` + `SMOKE_PASSWORD` | repo secret (optional, but wanted) | GitHub → Actions secrets |

The role's ARN looks like
`arn:aws:iam::<account-id>:role/goye-github-deploy`. The trust policy must name
`repo:infoflexcom/Go-ye:ref:refs/heads/main` **and** allow the environment-scoped
workflows; the terraform stack in `infra/bootstrap/` creates the policies, but the
role itself is one console step because a role cannot grant itself.

**What terraform then creates without further input** (`infra/terraform/main.tf`):
RDS PostgreSQL Multi-AZ with 30-day point-in-time recovery, ElastiCache Redis,
ECS Fargate API service with autoscaling, S3 + CloudFront for releases, ACM
certificate, Route 53 records, CloudWatch alarms to SNS, and the
`/goye-staging/*` and `/goye-prod/*` parameters that hold the secrets below.

**Until then.** `docker-compose.yml` gives you the same schema locally, and
`infra/scripts/test-restore.sh` exercises the restore against it (it exits **77**,
not 0, when `pg_dump` is missing — a green that tested nothing would be worse).

**Cost to expect.** Staging: a single-AZ RDS `db.t4g.micro`, one small task, no NAT
gateway → roughly **$25–40/month**. Production as defined (Multi-AZ RDS, NAT per
AZ, 2–10 tasks): roughly **$180–260/month** before SMS. If that is too high for the
pilot, say so — `main.tf` takes `multi_az` and the NAT count as variables, and the
cheaper shape should be a decision, not an accident.

---

## 5. SMS — the login path for everyone who is not an Admin

**Why it is first among the "product" items.** Admin signs in with email and a
password; **every other role signs in with a phone number and a 6-digit code**. With
`SMS_PROVIDER=mock`, the code is printed to the API log and stored in memory. That
is right for CI and wrong for a parish: a leader with no code cannot use the app.

**Pick one.** Termii is the pragmatic choice for Nigerian numbers (local sender IDs,
NGN billing, better delivery to MTN/Airtel/Glo/9mobile). Twilio works globally and
costs more per message.

| Item | Termii | Twilio |
|---|---|---|
| Account | termii.com — needs a business name and CAC number for a custom sender ID | twilio.com |
| Key | `TERMII_API_KEY` | `TWILIO_ACCOUNT_SID` + `TWILIO_AUTH_TOKEN` |
| From | `TERMII_SENDER_ID` (e.g. `GoYe`) | `TWILIO_FROM` (a purchased number) |
| Also set | `SMS_PROVIDER=termii` | `SMS_PROVIDER=twilio` |

**Where it goes.** These are *not* created by terraform, because terraform cannot
invent a key you have not bought. Two kinds, and the difference matters:

| Kind | Example | Where |
|---|---|---|
| Secret | `TERMII_API_KEY`, `TWILIO_AUTH_TOKEN` | SSM `/goye-prod/integrations/termii-api-key`, `SecureString` |
| Plain setting | `SMS_PROVIDER=termii`, `SMS_MONTHLY_CAP` | terraform variable `sms_provider` (already wired) |

A secret added to SSM by hand must also be **named in the task definition's
`secrets` list**, or the container never sees it. That is one line in
`infra/terraform/main.tf` plus a `terraform apply`; it is not automatic, and a
secret sitting in SSM with no `secrets` entry looks identical to a missing one from
the API's side. **Not** a GitHub secret: the API reads these at runtime.

**Two things that will bite you.**
- A custom sender ID in Nigeria needs registration (sender IDs are alphanumeric and
  must be approved per network). Start that early; until it clears, messages go out
  with a shared short code and some networks filter them.
- `SMS_MONTHLY_CAP` defaults to **2000**. When a channel hits its cap, the API
  refuses rather than overspends (`cap_reached`). Set it deliberately: a
  five-parish pilot uses a few hundred OTPs a month; a national rollout does not.

**Until then.** Everything works in dev and CI, because the mock is the default and
the tests read the code out of the provider. Real phones get no codes.

---

## 6. Google Play — Android (6.3)

**What you buy.** A Google Play Developer account, **$25 one-off**, at
play.google.com/console. It requires identity verification (a government ID) and
takes a few days.

**What to send me / put in the repo.** The account email, and then the signing
material:

| Secret | How to produce it |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | `keytool -genkeypair -v -keystore release.keystore -alias goye -keyalg RSA -keysize 2048 -validity 10000` then `base64 -w0 release.keystore` |
| `ANDROID_KEYSTORE_PASSWORD` | the store password you chose |
| `ANDROID_KEY_ALIAS` | `goye` (or whatever you chose) |
| `ANDROID_KEY_PASSWORD` | the key password you chose |

All four go in **GitHub → Actions secrets**. `keytool` ships with any JDK; nobody
needs the Android SDK to make the keystore.

**Then, in Play Console:** create the app, upload the first `.aab` to **internal
testing**, complete *App content* (Data Safety, content rating, target audience,
privacy policy URL), then promote to **closed**, then **production**. The listing
copy, the feature-graphic brief and the Data Safety answers are already written in
`docs/store/android/` — copy them in rather than writing new ones.

**What happens without it.** `android-release.yml` builds and then **fails** at the
verification step, naming the missing secret. That is deliberate (D-44): a
debug-signed APK handed to a parish cannot be updated later, and a silent success
would hide that until the day it matters. The pilot can still install a
debug-signed APK by hand for testing, but it must not be distributed.

---

## 7. Apple — iOS (6.4)

**What you buy.** The Apple Developer Program, **$99/year**. A free Apple ID can
build to its own device only; TestFlight and distribution need the paid programme.
Enrolment for an organisation needs a D-U-N-S number, which can take a week or more.

**What it needs.** A **macOS machine** (or a Codemagic account, which rents one).
There is no macOS runner in this repository's CI and none in the sandbox this code
was written in, so the iOS build has never run — `ios.yml` is a documented stub that
refuses to build (`if: false`) rather than pretending.

**Where it goes.**

| Item | Format | Where |
|---|---|---|
| App Store Connect API key | `.p8` file + key ID + issuer ID | Codemagic (preferred) or repo secrets |
| Distribution certificate | `.p12` + password | Codemagic |
| Provisioning profile | `.mobileprovision` | Codemagic |
| Bundle ID | `com.infoflex.goye` — already set in the Xcode project | Apple Developer portal |

**Then:** TestFlight internal → external, and the review notes in
`docs/store/ios/` carry the demo account the reviewer needs.

**What happens without it.** iOS is not built. Android and Windows are unaffected.

---

## 8. Windows code-signing certificate (6.5)

**What you buy.** An **OV** (organisation-validated) code-signing certificate from a
CA such as Sectigo, DigiCert or Certum, **roughly $200–400/year**. Since June 2023
these are issued on hardware tokens or in a cloud HSM; a plain `.pfx` file is no
longer offered to new customers. **EV** certificates ($400–700) skip SmartScreen
reputation-building but are not required.

**Why it matters.** Without a signature, every user sees *"Windows protected your
PC — Microsoft Defender SmartScreen prevented an unrecognised app from starting"*
and must click *More info → Run anyway*. `docs/INSTALL_WINDOWS.md` documents that
path, so an unsigned installer is **usable**; it is just frightening, and a parish
secretary will phone someone about it.

**Where it goes.** The signing step belongs in `.github/workflows/windows.yml`
immediately after the Inno Setup build, using `signtool` with the certificate from
the token or cloud HSM. That step is **not written** because it cannot be tested
without the certificate — writing it blind would produce a workflow that fails at
the one moment nobody can debug it. When the certificate exists, this is a
half-hour job and the workflow's verify step gets `signtool verify /pa`.

**Meanwhile.** `GoYe-Setup-0.5.0.exe` builds, installs and updates itself after the
SmartScreen click. The **updater verifies the installer's SHA-256 against the value
the API publishes** (D-49), which is the part that can be proved without a
certificate — and a hash from the API is worth exactly as much as the TLS that
carries it, which is why item 1 matters here too.

---

## 9. Crash reporting — Sentry (5.3)

**What you buy.** A Sentry account; the free tier (5k events/month) is enough for a
pilot. Create **two projects** — `goye-api` and `goye-desktop` — so a Dart crash and
a NestJS exception are not counted in one bucket.

| Item | Where |
|---|---|
| `SENTRY_DSN` (server) | SSM `/goye-prod/sentry/dsn` (terraform `sentry_dsn`) |
| `GOYE_SENTRY_DSN` (app, at **build** time) | GitHub secret `GOYE_SENTRY_DSN` |
| `SENTRY_ENVIRONMENT` | terraform `environment` (already wired into the task) |
| `GOYE_RELEASE` | terraform `release`, the tag, e.g. `v0.6` |

The DSN is a **public** identifier, not a secret, but it is still not committed:
it is baked into the app binary at build time, and a client DSN in the repo is how
one ends up in two products at once.

**What happens without it.** The API logs crashes and keeps serving; the app prints
them. Nothing is reported from the field — which for a pilot means the one thing
you most need (what broke on a 2 GB phone in Ibadan) is the one thing you do not
have.

---

## 10. Optional channels — WhatsApp, push, email

All three default to `mock` and are capped monthly. Left unset, messages queue in
the app and are delivered when a channel exists; nothing is lost, nothing is sent.

| Channel | Set these | Where |
|---|---|---|
| WhatsApp (Meta Cloud API) | `WHATSAPP_PROVIDER=meta` is a terraform variable; `WHATSAPP_TOKEN` and `WHATSAPP_PHONE_ID` are SSM secrets worth adding to the task's `secrets` list |
| Push (FCM) | `PUSH_PROVIDER=fcm`; `FCM_PROJECT_ID`, `FCM_ACCESS_TOKEN` in SSM — mint the token from the service account at deploy |
| Email (SMTP) | `EMAIL_PROVIDER=smtp`; `SMTP_URL` as an SSM secret, `SMTP_FROM` as a terraform variable |

A provider named without its credentials logs **one warning and stays mocked**. That
is deliberate: a typo in `SMS_PROVIDER` must not stop login codes.

---

## 11. The reviewer's demo account (6.3 and 6.4)

Both stores reject an app whose login cannot be exercised by a reviewer. Apple's
reviewer is in another country with no access to a Nigerian phone number, so:

- **Email + password** account, not OTP. The Admin role uses email login, so give
  the reviewer a **read-only Admin** account, or a `PARISH_PASTOR_ADMIN` with email
  login enabled.
- Put the address and password in the *App Review Information* field of the store
  listing, **not** in this repository and **not** in a screenshot.
- It must contain a little seeded data — an empty dashboard looks broken. Use
  `apps/api/src/db/scripts/seed.ts` on staging.

This is the one credential on the list that you generate rather than buy, and it
should be created **only** on staging, never production.

---

## 12. What is already done, so you do not pay twice

| Already in the repository | Where |
|---|---|
| Signing, keystore-readiness and artifact verification for Android | `.github/workflows/android-release.yml`, `tools/verify_android_release.py` |
| Inno Setup installer, per-user option, version stamped from pubspec | `installer/GoYe.iss`, `tools/check_installer.py` |
| SmartScreen instructions for an unsigned installer | `docs/INSTALL_WINDOWS.md` |
| Update endpoint with numeric version compare and a SHA-256 the client verifies | `apps/api/src/releases/`, `apps/mobile_desktop/lib/data/updater.dart` |
| Release catalogue wired into the task definition | `infra/terraform/main.tf` + `variables.tf` (`release_*`) |
| Store copy: short/long description, feature-graphic brief, screenshot list, Data Safety, content rating, reviewer notes | `docs/store/android/README.md` |
| Store copy: description, subtitle, keywords, screenshot spec, privacy nutrition labels, review notes | `docs/store/ios/README.md` |
| Privacy policy, ready to host | `docs/PRIVACY_POLICY.md` |
| Terraform for every resource above, two environments | `infra/terraform/` |
| A restore drill that asserts the restored database is intact | `infra/scripts/test-restore.sh` |
| Org-structure import template and tool | `docs/ORG_IMPORT_TEMPLATE.csv`, `apps/api/src/db/import-org.ts` |

---

## 13. Order to do these in

1. **Domain** (item 1) — everything with a URL waits on it.
2. **AWS account + deploy role** (item 2) — unblocks staging, which unblocks
   everything that needs a server to talk to.
3. **SMS provider** (item 3) — the longest business-verification tail; start the
   sender-ID registration the day the account exists.
4. **Play account + keystore** (items 4, 5) — the keystore takes ten minutes, the
   account takes days.
5. **Apple Developer Program** (item 6) — start enrolment early; D-U-N-S is slow.
6. **Sentry** (item 8) — ten minutes, and it makes the pilot measurable.
7. **Windows certificate** (item 7) — can arrive last; the installer works unsigned.
8. **WhatsApp / push / email** (item 10) — genuinely optional for a pilot.

---

## 14. Handing these over safely

When you have a value, do **not** paste it into a chat, an email or a commit. Put it
where the row above says. If you must send it to a person, use a password manager's
one-time link, and rotate it after the pilot if it has been shared at all.

Then tell whoever is building: *"secret X is set"* — not the value. The next step is
a deployment, and the operating procedure for that is
[`docs/DEPLOY_RUNBOOK.md`](DEPLOY_RUNBOOK.md).

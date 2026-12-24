# Release process

How a version number is decided, how a release is cut, and where every artefact
lives. Phase 8.3.

This document describes what exists in this repository. Where a step would need
something that does not exist yet, that is said rather than described as if it did.

---

## The short version

| Question | Answer |
|---|---|
| Where is the app's version? | `apps/mobile_desktop/pubspec.yaml`, line `version: X.Y.Z+build` |
| Where does the API's version come from? | Not from `package.json` in any meaningful way; the spec says `0.2.0`, and no route reports it. See "The API has no version endpoint" below. |
| What do clients see as "the latest release"? | `GET /releases/latest?platform=…&version=…&build=…`, fed from terraform `release_*` variables (`docs/DEPLOY_RUNBOOK.md` §5) |
| How often do we release? | Monthly, on the first working week — see "Cadence" |
| How is a hotfix released? | Same pipeline, a patch version, and the minimum-version gate left alone — see "Hotfix path" |
| Where is the changelog? | `CHANGELOG.md`, one section per release |

---

## Cadence

**Monthly minor release.** One planned release per month, in the first working
week, cutting from `main` once CI is green on every workflow. A minor release
carries the month's features. The version's minor component goes up
(`0.8.0` → `0.9.0`); the build number in `pubspec.yaml` goes up by one every
release, because Android requires it to increase and Play Store will reject a
build number it has already seen.

**Patch releases** (`0.9.1`) are for defects found in the field. They are cut from
the release tag, not from `main`, so a patch cannot carry unreleased features.
Keeping a patch branch is one `git checkout -b hotfix/0.9.1 v0.9` away and needs no
new machinery.

**Phase tags** (`v0.8`) mark the end of a phase of work and are not the same thing
as a client release: a phase tag says "this milestone is done", a release tag says
"this build is in people's hands". Both are kept because they answer different
questions, and confusing them is how a version goes missing — see "Known defect"
below.

### What "green" means before a release

Not "the tests pass". The release is cut only when **every workflow on the release
commit has reported success** — the run list is the record, and a workflow that did
not run is not a workflow that passed. There are twelve, and these are their names
as CI reports them (`.github/workflows/`):

| Workflow | File |
|---|---|
| API — lint, test, build | `api.yml` |
| OpenAPI + Dart client | `openapi-client.yml` |
| Flutter — analyze and test | `flutter.yml` |
| Docker — compose smoke test | `docker.yml` |
| Infra — validate, plan, restore drill | `infra.yml` |
| Windows — release build | `windows.yml` |
| Android — debug build | `android.yml` |
| Android — emulator smoke run | `android-emulator.yml` |
| Android — low-end usability (2 GB) | `android-lowend.yml` |
| Android — pilot release (AAB + signed APK) | `android-release.yml` |
| iOS — build (stub, macOS runner required) | `ios.yml` |
| Deploy — build image, migrate, roll out | `deploy.yml` |

Two of these do not run on every push: `android-release` needs a tag or a manual
dispatch, and `deploy` runs on `main` and by dispatch. A release commit must show
both of them having run, not merely the six that fire on every push.

A workflow that is flaky or skipped blocks the release and is fixed or explained in
the release notes. This is a deliberate cost: a release that ships with an
unexplained unrun job teaches everyone that the gate is decorative.

---

## Cutting a release

1. **Decide the number.** Minor by calendar month, patch for a hotfix. Write it
   down before editing anything, so the changelog and the build number cannot
   disagree.

2. **Bump the app.** In `apps/mobile_desktop/pubspec.yaml`, set
   `version: X.Y.Z+N` where `N` is the previous build `+ 1`. This single line
   feeds Android's `versionCode`/`versionName` (via `flutter.versionCode` /
   `flutter.versionName`) and the Windows runner's version resource (D-38), so it is
   the one number that must be right.

3. **Write the changelog entry.** `CHANGELOG.md`, newest at the top, in the format
   under "Changelog" below. Written for a parish leader, not for the person who
   wrote the code.

4. **Push and wait for every workflow.** Tag only after the run list is fully green
   on that commit (see "What green means").

5. **Tag.** `git tag -a vX.Y.Z -m "…" && git push origin vX.Y.Z`. The tag is what
   a later hotfix branches from.

6. **Build and upload the artefacts.** Android and Windows build in CI
   (`android-release.yml`, `windows.yml`) and upload. iOS is **not** built or
   distributed from this repository — see "iOS" below.

7. **Publish the release to clients.** Follow `docs/DEPLOY_RUNBOOK.md` §5 exactly:
   upload the artefact, compute `sha256` **from the uploaded file**, set the
   `release_*` terraform variables, apply, then curl `/releases/latest` to confirm
   what a client will actually see. Bump the catalogue **when the artefact exists**,
   never before — otherwise every client is pointed at a download nobody can fetch.

8. **Raise the minimum version only if necessary.** `RELEASE_<PLATFORM>_MINIMUM` is
   the gate that forces an update. Raising it strands users on old builds who
   cannot download the new one; do it only when the old build genuinely cannot talk
   to the new API.

---

## Hotfix path

For a defect a user is hitting now.

1. `git checkout -b hotfix/X.Y.Z vX.Y` — from the **release tag**, not `main`.
2. Fix, with a test that fails without the fix.
3. Bump the build number and the patch version; add a `### Fixed` changelog entry.
4. Push the branch, open a PR, get it reviewed. A hotfix is not an excuse to skip
   review; it is an excuse to skip the monthly train, and only that.
5. Merge, tag `vX.Y.Z`, cut the artefact, publish per `DEPLOY_RUNBOOK.md` §5.
6. Merge the hotfix branch **back into `main`** so the next release does not
   reintroduce the defect. The failure to do this is the classic reason a fixed bug
   returns a month later.

**Out-of-band urgency.** If a release cannot wait for CI (it almost never cannot —
the pipeline is faster than debugging a bad deploy), the minimum-version gate is the
lever: raising `RELEASE_<PLATFORM>_MINIMUM` forces everyone onto a build you
control, which is a safer emergency action than shipping an untested one.

---

## Changelog

`CHANGELOG.md` at the repository root. Newest first. Each release is a heading with
the version and the date, then three optional lists. Keep a Changelog's vocabulary:

```markdown
## [0.9.0] — 2027-01-06

### Added
- An in-app feedback button, and an inbox where Admin reads what people send.

### Changed
- The follow-up list now sorts by how overdue a task is.

### Fixed
- A convert's name no longer shows blank after a retry.

### Security
- Anything a user must know about a security fix.
```

Rules that keep the file useful:

- **One entry per change a user could notice.** "Refactored the sync service" is not
  a changelog entry; "Sync now survives a dropped connection" is.
- **No secrets, no personal data, no internal URLs.** A changelog is public-facing
  in spirit even when it is not public.
- **The `Security` heading is mandatory when it applies**, and says what a user must
  do, not what was patched. "Change your password if you have not since 1 December"
  is the useful sentence.
- **A version in the changelog must exist as a tag.** The changelog is where a
  support person looks up what changed; if it names a version with no tag, they
  cannot find out more.

---

## Version numbers: what they mean here

`MAJOR.MINOR.PATCH`, with the build number after `+`.

| Component | Bumps when | Current |
|---|---|---|
| `MAJOR` | A change that breaks compatibility with an old client or the API's contract | `0` — pre-1.0, so this is not yet in use |
| `MINOR` | A month's features | `0.8` at the end of Phase 8 |
| `PATCH` | A hotfix | — |
| `+build` | Every release, no exception | follows the release |

**Pre-1.0 honesty:** until the pilot is complete, `MAJOR` stays `0` and a MINOR bump
may still change behaviour in ways a 1.0 would not allow. Saying `1.0.0` before the
pilot would claim a stability that has not been tested in the field.

---

## The phase tag and the release tag are different

- **Phase tags** (`v0.1` … `v0.8`) mark the end of a phase of the build. They are
  cut when that phase's exit gate is green, and they describe the *project's*
  progress.
- **Release tags** (`vX.Y.Z`) mark a build handed to users. They describe the
  *product's* state.

They will often have the same number and mean different things. That is a known
source of confusion and the reason both rules are written down here.

---

## Resolved: the app version had drifted from the phase

**Fixed at the close of Phase 8; kept here as the record of what went wrong.**

`apps/mobile_desktop/pubspec.yaml` had read `version: 0.5.0+5` since Phase 6.5
(`e57d6f0`). Phases 7 and 8 added a training pack, the KPI report, monitoring and
feedback, and none of them touched that line — so the app reported **0.5.0** while
the code was at Phase 8, including in the `app_version` stamped into every feedback
message. The `/releases/latest` fallback catalogue named `0.5.0`/build `5` too, and
there is no `v0.5` tag (the tags run `v0.4` → `v0.6`).

**Three sources of truth drifted because nothing compared them.** They were
`pubspec.yaml`, the compiled-in constant in `data/updater.dart`, and the API's
fallback catalogue. A fourth, `GoYeStrings.version` in `app_strings.dart`, was dead
code whose own comment promised it was "kept in step".

**The fix, at the Phase 8 close:**

- All four now read `0.8.0` / build `8`, and the API's fallback builds moved to `8`
  with them — a lower fallback than pubspec's would make Play reject the upload after
  the artefacts were built.
- The **minimum-version gate stayed at `0.4.0` deliberately**. Raising it is not part
  of a routine release: it strands users on old builds who cannot download the new one.
- `tools/check_version.py` now fails CI when any of the four disagrees, or when a
  `--tag vX.Y` does not match the app's major.minor. `tools/test_check_version.py`
  induces each of six drifts in a scratch copy first, because a checker that has only
  seen a clean tree is not a checker (D-58).
- It runs in **both** `openapi-client.yml` and `flutter.yml`, because a change to
  `pubspec.yaml` alone matches only the second — which is precisely the change that
  caused the drift.

**The `v0.5` tag was not added retroactively.** A tag added months later is a claim
that the build was released then, and it was not; the gap is recorded instead. My
recommendation stands (D-65).

**What is still not true:** the app version is now correct, but *no release exists* —
`0.8.0` is the version of a build nobody has installed. `apps/api` reports no version
at runtime (see below).

---

## iOS

There is no iOS release from this repository. `ios.yml` builds and tests on a macOS
runner, which proves the app compiles and its tests pass on that platform; it does
not produce a signed `.ipa` or upload to TestFlight, because that needs an Apple
Developer account, certificates and provisioning profiles that are owner-only
credentials (see `docs/CREDENTIALS_NEEDED.md`).

`/releases/latest` has an `ios` platform with a TestFlight join URL, and returns
`0.5.0`/build `5` from the same drifting catalogue. **This has never been exercised
on a real iPhone.** It is recorded as an open item, not demonstrated.

---

## The API has no version endpoint

`GET /releases/latest` describes **clients**, not the server. Nothing in the API
reports which version of itself is running: `main.ts` stamps the OpenAPI document
`0.2.0` and `package.json` says `0.1.0`, and neither is served at runtime.

That means a support conversation cannot start with "which API version are you
hitting" — the only answer available is the deploy timestamp, from the cloud
provider's console.

**Not fixed here**, because it is an API change with a spec and a client to
regenerate, and this phase's 8.3 scope was agreed as feedback plus release
documentation. The cheap fix is a `version` field added to `GET /health`, which
already exists and is already public and already probed by CI; it is recorded here
so the next person does not have to rediscover it.

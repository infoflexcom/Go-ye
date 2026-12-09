# Phase 8.7 — Final verification

What was run, what it proved, and what could not be run here. Phase 8.7 asks for a full
test suite, the hierarchy suite, a load test, clean-install smoke tests on Android,
iPhone and Windows, and confirmation that all three clients show the same database
data. **Not all of that can be done from this build sandbox**, and this document says
which is which rather than presenting a green summary of the parts that were easy.

---

## 1. What was executed in this sandbox, and the result

| Check | Command | Result |
|---|---|---|
| Full API test suite | `jest` in `apps/api` | **255 passed, 17 suites** |
| Type check | `tsc --noEmit` | clean |
| Lint | `eslint src --max-warnings=0` | clean |
| OpenAPI spec | `npm run openapi` | 72 paths, 84 operations, 97 schemas |
| Dart client generation | `tools/gen_dart_client.py` | 97 models, 84 operations |
| Client structural check | `tools/check_dart_client.py` | OK |
| Dart symbol consistency | `tools/check_dart_symbols.py` | OK (59 lib + 27 test files) |
| Translations | `tools/check_i18n.py` | 487 keys × 6 languages, all present |
| Feedback migration | executed against PostgreSQL 16 | constraints and the vote key made to fail on purpose; all fired |
| `/metrics` and `/operations` | live `node dist/main.js` | 200 with correct content type; exposition accepted by a real Prometheus parser; `/operations` 401 unauthenticated |
| Version sources agree | `tools/check_version.py --tag v0.8` | OK — pubspec `0.8.0+8`, compiled default, display constant and three API fallbacks all agree, and the tag matches |
| That check catches drift | `tools/test_check_version.py` | **6 induced drifts caught, 3 legitimate cases pass** — including the build number regressing, which Play would reject after the artefacts are built |

Nine of those ten were run in this session and their output is in the transcript. The
feedback migration check was the one that needed a database, and it ran because
`021` needs no `ltree` GiST opclass.

---

## 2. What could not be run here, and why

| 8.7 asks for | Why it cannot run in this sandbox | Where it does run |
|---|---|---|
| **Hierarchy suite** | Needs a fully migrated schema. This PostgreSQL build has **no `ltree` and no `btree_gist`**, so `org_units USING gist (path)` cannot be created and the migrations stop. Attempted in Phase 8.2 and abandoned with the reason recorded | CI: `api.yml` → "Hierarchy suite + route completeness + coverage gate", against a `postgres:16` service container. **Green on every Phase 8 commit** |
| **Load test** | Same blocker — it authenticates real seeded accounts and reads real dashboards, so it needs the migrated schema | Must run against a deployed instance; the harness is `apps/api/src/db/scripts/load-test.ts` and A-25 defines what its numbers mean |
| **Flutter analyze / widget tests** | No Dart SDK in this sandbox | CI: `flutter.yml`. **Green on `a1f0acf`** |
| **Android clean-install smoke test** | No emulator, no Android SDK | CI: `android-emulator.yml` — boots an emulator, installs the APK, launches it, and asserts the app signed in (§4) |
| **Windows clean-install smoke test** | No Windows runner | CI: `windows.yml` → `tools/windows_login_gate.ps1` |
| **iPhone smoke test** | No macOS, and no Apple account or certificates | **Nowhere. This has never been done.** See §5 |

The pattern is consistent: **everything requiring a real database or a real device runs
in CI and is green; everything requiring iOS has never run anywhere.**

---

## 3. The hierarchy suite — what it actually asserts

It is worth stating, because "the hierarchy suite passed" could mean almost nothing.
`apps/api/test/hierarchy/hierarchy.e2e-spec.ts` runs against a **real PostgreSQL**, with
every request going through the real HTTP API with a real JWT — NestJS guards → SQL →
RLS, nothing mocked. It covers eleven things:

1. Parish isolation, and that a sibling parish is blocked
2. Area roll-up
3. Zone roll-up
4. Province roll-up
5. Region roll-up
6. Country isolation
7. Admin drill-down, and that the totals add up
8. Create is permitted in the caller's own unit only
9. Moving a unit updates visibility for the new parent's readers
10. Member roll-up
11. **Dashboards equal the SQL ground truth** — the expected numbers come from SQL, not
    from the API, so an API bug cannot agree with itself

Item 11 is the one that makes "all three clients show the same database data"
meaningful: if the dashboard equals the database for a given caller, then any client
that renders that dashboard shows the database's data.

---

## 4. Cross-client evidence: do all three show the same data?

The brief asks to confirm this. Here is exactly what is proven and what is not.

**What CI proves (Android, Windows).** Both workflows build the app with
`--dart-define=GOYE_GATE_EMAIL=admin@goye.test --dart-define=GOYE_GATE_PASSWORD=…`
against a **real PostgreSQL service container with the real schema**, then install and
launch the built binary. `lib/main.dart` signs that account in before `runApp` and
prints one line:

```
GOYE_GATE login ok=true status=signedIn unit=<uuid> error=none
```

`tools/android_emu_login.sh` waits for `login ok=true`; `tools/windows_login_gate.ps1`
reads the same status from disk (a Windows GUI binary has no stdout). Both are
**green on Phase 8 commits.**

That proves: the same account authenticates through the same API on both platforms, gets
a real token, and resolves the same unit — against the same live database. Since the
app renders from that authenticated API, **Android and Windows are shown to display the
same data.**

**What is not proven.** The gate proves sign-in and session resolution, not that every
screen renders identically on both. It is a smoke gate, not a visual diff. Nothing here
compares a table of figures across clients. If the brief means the latter, that test
does not exist and is not claimed.

**iPhone is not in this proof at all.** `ios.yml` runs no gate — it has zero
`GOYE_GATE` defines (checked). iOS compiles and its unit tests pass; it has never
signed in against a backend on a device.

So the honest statement is: **Android and Windows are verified against the same
database; iPhone is not verified at all.**

---

## 5. iPhone — the gap, stated once

Every iOS claim in this project rests on the same fact: `ios.yml` builds the app and
runs its tests on a macOS runner, which proves the **code compiles** for that platform.
It does not prove the app works on a phone, and it produces no signed artefact. To
close this needs, in order:

1. An Apple Developer Program account (`CREDENTIALS_NEEDED.md` #6 — not supplied).
2. Signing certificates and a provisioning profile.
3. A CI secret to hold them, and a change to `ios.yml` to export a signed `.ipa`.
4. A device or TestFlight pass with the `GOYE_GATE` defines, mirroring the Android and
   Windows gates.

Until then the `/releases/latest` `ios` entry points at a TestFlight URL that has never
been exercised. That is written in `SYSTEM_BIBLE.md` §11 and `FINAL_REPORT.md` too,
because it is the single largest "supported platform" claim that is not backed.

---

## 6. The load test

Not run here (§2). The recorded figure is from Phase 5.2 and remains the only one:

> **2 s p95 at 100 concurrent virtual users on a 2-core sandbox** — not the proposal's
> 10,000 users.

A-25 states precisely what that does and does not prove: the harness is one Node
process, so its own event loop bounds concurrency long before the database does; the
per-request cost is index lookups rather than scans, so 10,000 users is an
extrapolation, not a measurement. **It must be re-run against the deployed pilot
instance and the number recorded there before anyone quotes it to the Board.**

Running it here would fail at the first query, because there is no migrated schema to
query.

---

## 7. What remains open at the end of Phase 8

Not a defect list — a list of things that are **not software** and therefore cannot be
closed by a commit.

| Open item | Blocks | Owner |
|---|---|---|
| Ten credentials in `CREDENTIALS_NEEDED.md` | Any deployment at all | Owner |
| A real SMS provider | Non-Admin login from a real phone | Owner |
| The pilot in five parishes | The proposal's own gate to Phase 2 | Directorate |
| iOS account, certificates, device run | Any iPhone claim | Owner |
| A production load test | The 10,000-user figure | Whoever deploys |
| The annual independent audit | The proposal's promise before real names at scale | Board |
| Screenshots and video tutorials | Phase 7's training pack is guides only | Directorate |

Every one of these appears in `FINAL_REPORT.md` §6 as well, with a recommended order.
They are repeated here because a verification document that ends "all green" while
these are open would be the exact overstatement this project has avoided throughout.

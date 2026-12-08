# Assumptions

Requirements come from `docs/MASTER_SPEC.md` only. Where the spec is silent, the assumption used is recorded here.
Rule: never invent requirements. If an assumption turns out wrong, correct it here and change the code.

## Phase 1

| # | Assumption | Why | Impact if wrong |
|---|---|---|---|
| A-1 | Application ids are `com.infoflex.goye` (Android `applicationId` / namespace, iOS bundle id prefix). | The spec names the product Go-Ye and the builder Infoflex but no reverse-DNS id. | Changing later means renaming the Kotlin package + regenerating iOS signing; cheap in Phase 2, expensive after store submission. |
| A-2 | Minimum Android API level follows the Flutter 3.47 default (`flutter.minSdkVersion`, currently 24). | Offline-first + SQLCipher + modern TLS need a reasonably recent floor; Flutter's default is the safest baseline. | If RCCG field phones are older, the floor must be lowered and SQLCipher re-validated. |
| A-3 | Windows target = 64-bit x64 only (`build/windows/x64`). | Matches what `flutter build windows --release` emits on `windows-latest`. | An x86 build would need extra toolchain work. |
| A-4 | "Built by Infoflex" is text + the Infoflex logo in the splash footer and the Windows installer publisher field. | Spec: `logo-source.png` is for the credit only, never an app icon. | None; purely presentation. |
| A-5 | iOS is not built in Phase 1 because no macOS runner/signing exists. | Spec allows stubbing with notes when no Mac runner is available. | iOS store readiness slips to a later phase; the project is already iOS-configured. |
| A-6 | English-only UI strings in Phase 1. | Multi-language (EN/Yoruba/Hausa/Igbo/French/Pidgin) is a core-module concern, not a hello-world concern. | Localisation work must land before pilot (Phase 5). |
| A-7 | `/health` is unauthenticated and public. | It is a liveness probe for compose/CI and contains no data. | Must stay PII-free; do not add DB stats to it. |
| A-8 | The convert is a person record, not a system user (no login). | Spec lists the convert among audience roles but gives no auth for them. | If converts must log in later, a separate "convert portal" identity is needed. |

## Phase 2

| # | Assumption | Why | Impact if wrong |
|---|---|---|---|
| A-9 | "Direct" means registered by that unit itself; "total" means that unit plus every unit below it (`path <@`). Every stats response returns both. | The spec asks for direct AND total without naming them; these names are used consistently in the API, the Dart client and the demo. | A different definition would change every dashboard number — cheapest to settle now. |
| A-10 | Only Admin may create or move org units; every level may create **records** (converts, members) in its own unit. | Spec: hierarchy management is Admin; "every unit records converts/members". | If leaders need to add sub-units, a rule change plus RLS change is needed. |
| A-11 | Editing/deleting a record is allowed only on rows owned by the caller's **own** unit (Admin: any). Reading is allowed across the whole subtree. | Spec: read = own unit + descendants; writes = own unit only; Admin global. | If a zone leader must edit a parish's record, the RLS `UPDATE` policy needs widening. |
| A-12 | A record outside scope answers `404`, not `403`, so the API never confirms that a record exists elsewhere. A rejected **create** stays `403` (RLS raised it). | Avoids leaking the existence of other units' people while keeping error semantics honest. | Clients must treat 404 on edit as "not yours or not there". |
| A-13 | Phone login is the only self-service login. Admin also gets email + password; leaders without a password use OTP. | Spec names OTP phone login and email+password for Admin. | Adding leader passwords is additive, no schema change. |
| A-14 | A user belongs to exactly one unit; Admin belongs to none (`org_unit_id IS NULL`). | The JWT carries one unit, so one path per caller. | Multi-unit users would need a join table and a different `app_user_path()`. |
| A-15 | Stage order is `New Convert → Believers' Class → Baptismal Class → Baptised → Planted in Parish`, and only "Planted in Parish" can be promoted to member. Promotion happens once. | Spec gives the flow and the promotion rule; "once" prevents duplicate people. | Allowing skipped stages would need a different guard on the update. |
| A-16 | A member's register lives at the unit that records it; totals roll up the same way as converts. | Spec: every unit records members; totals roll up with the same visibility. | None; symmetric with converts. |
| A-17 | Rate limits ship as env-tunable defaults (5 OTP requests / 10 min / IP, 10 verifications, 10 logins/min, 30 refreshes/min). | Spec requires rate limiting but no numbers. | Adjust `RATE_LIMIT_*` without a code change. |
| A-18 | SMS stays mocked until Phase 4; the code is printed to the API log in dev and echoed in tests. | Phase 2's gate is the backend skeleton, not vendor integration. | Twilio/Termii drop in behind `SmsProvider`. |
| A-19 | Bulk seed (`--bulk=10000`) creates converts and members at random existing units rather than spreading evenly. | Goal is realistic volumes for dashboard performance, not a distribution guarantee. | Per-unit counts in a bulk run are uneven; the ≥2 rule is proven by the default seed. |
| A-20 | The device store is an app-private JSON file today, not SQLCipher. The queue and caches are only as protected as the OS sandbox. | No pub.dev access in the build sandbox, so an encryption plugin cannot be compiled or reviewed here (D-18). | Phase 4 (Security) must swap `LocalStore` for SQLCipher before the app handles real convert data on shared devices. |
| A-21 | The app downloads exports into its own directory and shows the path; it does not open the OS file picker or a browser. | Avoids putting a bearer token in a URL and avoids two pub.dev plugins (D-23). | One extra step for the user; a later plugin can remove it without an API change. |
| A-22 | The API answers some fields in `snake_case` (raw SQL columns) and others in `camelCase` (computed aliases); generated models read both spellings. | Making every route consistent is a larger refactor than this phase needs, and a client that tolerates both cannot be broken by the next one. | If a route is normalised later, the tolerant reader keeps working; no client change is required. |
| A-23 | The phone bottom bar shows four destinations; the rest sit behind "More". Windows shows every destination in the sidebar. | Six labelled items do not fit a 360 dp phone without truncating each label. | A feature added later needs a `primary:` decision, not a layout change. |
| A-24 | Dashboard figures are read from the `unit_stats` roll-up rather than counted live, and a row older than one hour is rebuilt on read. | Live counts cost 4.4–8.2s per dashboard at 1,000,000 converts (Phase 5.2), against a 2s budget. The triggers keep the cache exact; `GET /stats/unit/:id/verify` and the hierarchy suite compare it with live counts. | A cache bug becomes a failing test rather than a wrong number. The one-hour window bounds staleness for a human reader; a bulk import that defers statistics must call `refresh_all_unit_stats()` (34s at 1M rows) before declaring success. |
| A-25 | The Phase 5.2 load test proves the 2s p95 budget at 100 concurrent virtual users on a local 2-core sandbox, not at the spec's 10,000 users. | The sandbox has 2 cores and 3 GB; the harness is a single Node process, so its own event loop bounds concurrency long before the database does. | 10,000 users is an extrapolation from a flat per-request cost (index lookups, not scans), not a measurement. `load-test.ts` must be re-run against the deployed pilot instance and the number recorded in the pilot report before it is claimed. |
| A-26 | Crash-free sessions are measured from uncaught Dart errors plus Android vitals / TestFlight native crash reports, not from Sentry's session envelopes. | The app reports crashes without `sentry_flutter` (D-43), so it has no SDK session lifecycle to draw the SDK's own percentage from. | The 99.5% target is calculated and documented in `docs/PILOT_PLAN.md`. A later phase that can reach pub.dev can add session envelopes without changing the DSN plumbing or the scrubber. |

## Standing assumptions (from the spec, restated so we do not drift)

- One product, three clients, one backend, one database; a record created on any client appears on all.
- Hierarchy is strictly Admin > Country > Region > Province > Zone > Area > Parish; a parent is exactly one level above.
- Visibility is `path <@ user_unit.path` — never siblings, never parents.
- Consent (`consent_given = true` + timestamp) is mandatory before a convert is stored.

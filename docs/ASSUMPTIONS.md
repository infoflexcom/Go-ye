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

## Standing assumptions (from the spec, restated so we do not drift)

- One product, three clients, one backend, one database; a record created on any client appears on all.
- Hierarchy is strictly Admin > Country > Region > Province > Zone > Area > Parish; a parent is exactly one level above.
- Visibility is `path <@ user_unit.path` — never siblings, never parents.
- Consent (`consent_given = true` + timestamp) is mandatory before a convert is stored.

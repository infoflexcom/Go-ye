# Go-Ye

**RCCG Soul-Winning & Follow-Up Portal** — Vision 2032 / LightUp Campaign.
Every soul followed up. Every tract counted. Every convert planted in a parish. Built by **Infoflex**.

One product, three clients, one backend, one database:

| Client | Output | Built from |
|---|---|---|
| Android | Google Play `.aab` | `apps/mobile_desktop` |
| iPhone | App Store `.ipa` | `apps/mobile_desktop` |
| Windows | `GoYe-Setup-x.y.z.exe` + portable `GoYe.exe` | `apps/mobile_desktop` |

A convert recorded on any client appears on all of them.

## Repository layout

```
apps/api/             NestJS API (TypeScript) — REST + OpenAPI, JWT
apps/mobile_desktop/  ONE Flutter app for Android, iOS and Windows
packages/shared/      Role / hierarchy / stage constants shared by API and app
assets/branding/      Source logos + generated icon sets (android, ios, windows)
docs/                 Spec, requirements, permission matrix, architecture, decisions
tools/                gen_flutter_platform.py — regenerates the Flutter platform folders
.github/workflows/    CI: API, Flutter, Android, Android emulator, Windows, iOS (stub), Docker
docker-compose.yml    Local Postgres 16 + Redis 7 + API
```

## Quick start

```bash
# API on http://localhost:3000
cd apps/api && npm ci && npm run start:dev
curl -s localhost:3000/health

# Full local stack (Postgres + Redis + API)
docker compose up --build
curl -s localhost:3000/health

# Flutter app (Windows desktop shown; use -d chrome / an emulator id as needed)
cd apps/mobile_desktop && flutter pub get && flutter run -d windows
```

## Documentation

- `docs/MASTER_SPEC.md` — the authoritative product spec.
- `docs/REQUIREMENTS.md` — user stories for every role.
- `docs/PERMISSION_MATRIX.md` — who may add/view/edit/export what, with the exact subtree rule.
- `docs/ARCHITECTURE.md` — system, hierarchy and ERD diagrams (Mermaid).
- `docs/ASSUMPTIONS.md`, `docs/DECISIONS.md` — every assumption and technical choice.
- `PROGRESS.md` — phase status and gate evidence.
- `docs/phase-1-demo.md` — what Phase 1 proved, with CI run links.

## Status

Phase 1 (Requirements & Foundations) complete, tagged `v0.1`. See `PROGRESS.md`.

## Branding rules (important)

- `logo.jpg` / `assets/branding/generated/logo-transparent.png` is the **app logo**: icon, splash, login, installer, store listing.
- `logo-source.png` is the **Infoflex** logo. It is used only for the "Built by Infoflex" credit (splash footer, About screen, installer publisher, docs). Never as an app icon.
- Palette: navy `#102A56`, green `#1E7B34`, red `#B3261E`, white.

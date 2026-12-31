PRODUCT: One product, three clients, ONE backend and ONE database:
1. Android app (Google Play, .aab)
2. iPhone app (Apple App Store, .ipa via TestFlight)
3. Windows desktop app as a double-clickable .exe (installer GoYe-Setup-x.y.z.exe + portable GoYe.exe)
A record created on any client must appear on all others.

WORKING RULES (so the build never crashes):
- Strictly phase by phase. Never start the next phase until the current Exit Gate is green.
- Small vertical slices: migration + API + tests + UI + commit. No big unverified batches.
- After every task run lint, type-check, unit tests. After every phase run integration tests and build all clients.
- main branch must always build. Use feature branches; merge only when tests pass.
- Keep PROGRESS.md updated after every task (phase, done tasks, failing tests, known issues, next step).
- Never invent requirements; write assumptions in /docs/ASSUMPTIONS.md. Record technical choices in /docs/DECISIONS.md.
- No secrets in code; use env vars and .env.example.
- If a change breaks the build, revert it and redo it smaller.
- Each phase ends with /docs/phase-N-demo.md (manual verification steps) and a git tag v0.N.
- Only write the single word DONE (on its own final line) when every Exit Gate of the phase is green. If anything fails, fix it and re-test; do not write DONE.

TECH STACK (change only with a note in DECISIONS.md):
- Clients: Flutter 3.x stable, ONE project for Android + iOS + Windows. Riverpod, go_router, responsive (phone/tablet/desktop with sidebar on Windows).
- Local offline store: SQLite via drift (SQLCipher encrypted) + sync queue.
- Backend: Node.js + NestJS (TypeScript), REST + OpenAPI, JWT access/refresh.
- Database: PostgreSQL (managed cloud) with ltree extension and Row-Level Security.
- Jobs: BullMQ + Redis. Notifications: FCM, SMS (Twilio/Termii), WhatsApp share links. Media: S3-compatible storage.
- CI: GitHub Actions; iOS via Codemagic or macOS runner. Monitoring: Sentry.
- Monorepo: /apps/mobile_desktop (Flutter), /apps/api (NestJS), /packages/shared, /infra, /docs, /assets/branding, PROGRESS.md

BRANDING:
- logo.jpg = the APP logo (RCCG-style emblem): app icon, splash, login, Windows installer icon, store icon. It has a white background; make a clean transparent PNG and generate all icon sizes (Android adaptive, iOS AppIcon set, Windows multi-size .ico, Play 512x512).
- logo-source.png = Infoflex company logo: ONLY for "Built by Infoflex" on splash footer, About screen, installer publisher, docs covers. Never as the app icon.
- App name: Go-Ye, subtitle "RCCG Soul-Winning & Follow-Up Portal". Palette from the logo (green, red, navy, white). High contrast, large touch targets, "as easy as WhatsApp".

CHURCH HIERARCHY (strictly top-down):
Admin (HQ) > Country > Region > Province > Zone > Area > Parish
- Admin is a global role, not an org unit. A unit's parent must be exactly one level above it.
- org_units: id, parent_id, level(country|region|province|zone|area|parish), name, code, path (ltree), address, lat/lng, leader_name, leader_phone, is_active.
- users: id, name, phone(unique), email, role, org_unit_id (null only for Admin), language, is_active.
- Roles: ADMIN, COUNTRY_LEADER, REGION_LEADER, PROVINCE_LEADER, ZONE_LEADER, AREA_LEADER, PARISH_PASTOR_ADMIN, SOUL_WINNER, FOLLOWUP_WORKER.
- converts: id, full_name, phone, gender, age_range, address, decision_date, language, consent_given (REQUIRED true), consent_timestamp, registered_by_user_id, owner_org_unit_id (ANY of the six levels), assigned_parish_id, assigned_followup_user_id, stage (New Convert > Believers' Class > Baptismal Class > Baptised > Planted in Parish), status, client_uuid (offline idempotency), timestamps.
- members: id, full_name, phone, email, gender, date_of_birth, address, marital_status, department, date_joined, is_active, org_unit_id, promoted_from_convert_id, client_uuid, timestamps.
- Also: followup_tasks, followup_logs, stage_history, tracts, tract_shares, audit_logs, sync_events, unit_stats (direct_converts, total_converts, direct_members, total_members, by_stage) refreshed incrementally + by background job.
- Indexes: GiST on org_units.path; B-tree on converts.owner_org_unit_id, members.org_unit_id, stage, created_at. Plan partitioning of converts by country.

ACCESS RULES (enforce in API AND PostgreSQL Row-Level Security, never only in the UI):
Every level (Country, Region, Province, Zone, Area, Parish) can ADD new converts directly to its own unit.
- Parish: sees all converts of its own parish only.
- Area: sees all converts of every parish under it + the area's own converts.
- Zone: sees all converts of every area under it (and their parishes) + the zone's own converts.
- Province: sees everything under it down to parishes + the province's own converts.
- Region: sees everything under it down to parishes + the region's own converts.
- Country: sees its whole country + the country's own converts.
- Admin: sees everything. Can open each country INDIVIDUALLY; sees total converts per region under the country, the total sum of converts per country, and a global grand total.
One-line rule: a user sees all records whose unit path equals or descends from their own unit's path (path <@ user_unit.path). Never siblings or parents. Edit and reassign follow the same subtree: each level's admin (parish pastor, area, zone, province, region, country leader, and Admin) may edit a convert and reassign it to a parish or follow-up worker inside their own subtree, for any convert in their own unit or below. Soul winners and follow-up workers may edit only their own unit's converts and may not reassign. Every edit and reassignment is written to `convert_audit` (who, when, before and after). Enforced in the API and in PostgreSQL RLS and triggers (migration 024).
Admin drill-down: Global > Country > Regions (each with totals) > Provinces > Zones > Areas > Parishes > individual converts.

MEMBER REGISTER: every church unit (parishes first, allowed at every level) can add, edit, deactivate, import (CSV/Excel) and export members with contacts. Total members shown per unit and rolled up with the same visibility rules (own/direct AND including-everything-below). A convert marked Planted can be promoted to member in one tap. Duplicate phone detection = warn, not block.

DASHBOARDS (per level): total converts (direct vs under hierarchy), by stage, % contacted within 24h, follow-up completion rate, neglected converts, baptised %, planted %, new this week/month, total members, tracts shared. Filters: date, stage, unit. Tap a number to drill down. Export PDF/Excel/CSV within visibility. Admin: country comparison + converts per region for the chosen country.

MODULES: A Digital Tract Sharing (library, multi-language EN/Yoruba/Hausa/Igbo/French/Pidgin, CMS, WhatsApp/SMS share with trackable links, analytics). B Convert Journey Tracker (60-second New Decision form with mandatory consent, nearest-parish suggestion, assign workers, stage pipeline with history, offline). C Follow-up Reminders (auto tasks: Day 1 call within 24h, Day 3 pray, Day 7 visit, weekly after; push/SMS/email; DONE + outcome; escalate overdue to pastor then area leader; monthly report). Cross-cutting: OTP phone login + email/password for admins, offline-first sync, multi-language UI, audit log, consent management and one-tap "remove my data".

SECURITY: consent before storing any convert; TLS; encryption at rest; encrypted local DB; RBAC + RLS; rate-limited OTP/login; audit log; NDPR + GDPR; no personal data in logs/crash reports.

WINDOWS .EXE: flutter build windows --release from the SAME project, same API/DB/login. Produce GoYe-Setup-x.y.z.exe (Inno Setup or signed MSIX: installs to Program Files, desktop + Start-menu shortcuts, logo icon, publisher "Infoflex", uninstall, upgrade) and portable GoYe.exe (or zipped release folder). Bundle VC++ runtimes; test on clean Windows 10/11. Desktop UX: sidebar, resizable window, shortcuts, sortable tables, bulk import/export, printing. Auto-update check on launch. Document SmartScreen "More info > Run anyway" in /docs/INSTALL_WINDOWS.md if unsigned.

PHASES (delivered one at a time by the user): 1 Requirements & Foundations; 2 System Design & Backend; 3 Core Modules (3.0 shell, 3.1 hierarchy mgmt, 3.2 converts, 3.3 members, 3.4 dashboards, 3.5 follow-up, 3.6 tracts); 4 Integration & Security; 5 Testing & Pilot (decision gate: pilot satisfactory? NO = back to Phase 3, YES = continue); 6 Deployment & Rollout; 7 Training & Adoption; 8 Monitoring & Continuous Improvement.

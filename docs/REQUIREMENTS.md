# Go-Ye — Requirements

Source of truth: `docs/MASTER_SPEC.md`. This document elaborates it into user stories; it does not add new requirements.
Product: Go-Ye, RCCG Soul-Winning & Follow-Up Portal (Vision 2032 / LightUp Campaign). Builder: Infoflex.
One product, three clients (Android .aab, iOS .ipa, Windows .exe), one backend, one database. A record created on any client appears on all.

## 1. Roles

| Role | Meaning |
|---|---|
| ADMIN | HQ global role, not an org unit (`org_unit_id` null). Sees everything. |
| COUNTRY_LEADER | Leads a Country unit. |
| REGION_LEADER | Leads a Region unit under a Country. |
| PROVINCE_LEADER | Leads a Province unit under a Region. |
| ZONE_LEADER | Leads a Zone unit under a Province. |
| AREA_LEADER | Leads an Area unit under a Zone. |
| PARISH_PASTOR_ADMIN | Leads a Parish unit (lowest level). |
| SOUL_WINNER | Field worker who shares tracts and records decisions. Belongs to a unit. |
| FOLLOWUP_WORKER | Worker assigned to follow up converts. Belongs to a unit. |

The Convert is the person being followed up (not a system user). Hierarchy is strictly top-down:
Admin (HQ) > Country > Region > Province > Zone > Area > Parish.
A unit's parent must be exactly one level above it. Units use an ltree `path`.

## 2. User stories

### 2.1 Admin (HQ)

- US-ADMIN-01: As an Admin, I can log in with email/password (plus OTP phone login) so that HQ staff have secure access.
- US-ADMIN-02: As an Admin, I can open each Country individually so that I can inspect one nation at a time.
- US-ADMIN-03: As an Admin, I can see total converts per Region under the chosen Country so that I can compare regions.
- US-ADMIN-04: As an Admin, I can see the total sum of converts per Country and a global grand total so that I can report to the Directorate.
- US-ADMIN-05: As an Admin, I can drill down Global > Country > Regions > Provinces > Zones > Areas > Parishes > individual converts so that every number is traceable to a soul.
- US-ADMIN-06: As an Admin, I can see country comparison and converts per region for the chosen country on the dashboard so that I can plan campaigns on evidence.
- US-ADMIN-07: As an Admin, I can manage the hierarchy (create/edit/deactivate units) and users so that the church structure stays correct.
- US-ADMIN-08: As an Admin, I can export reports (PDF/Excel/CSV) within visibility so that quarterly Board reporting is possible.

### 2.2 Unit leaders (Country, Region, Province, Zone, Area, Parish Pastor Admin)

- US-LEADER-01: As a unit leader, I can add a new convert directly to my own unit (owner_org_unit_id = my unit) so that outreach at my level is recorded even before parish assignment.
- US-LEADER-02: As a Parish Pastor Admin, I can see all converts of my own parish only so that I shepherd my parish without seeing siblings or parents.
- US-LEADER-03: As an Area Leader, I can see all converts of every parish under my Area plus my Area's own converts so that I can coordinate across my parishes.
- US-LEADER-04: As a Zone Leader, I can see all converts of every Area under my Zone (and their parishes) plus my Zone's own converts.
- US-LEADER-05: As a Province Leader, I can see everything under my Province down to parishes plus my Province's own converts.
- US-LEADER-06: As a Region Leader, I can see everything under my Region down to parishes plus my Region's own converts.
- US-LEADER-07: As a Country Leader, I can see my whole Country plus my Country's own converts.
- US-LEADER-08: As a unit leader, I can see my dashboard (total converts direct vs under hierarchy, by stage, % contacted within 24h, follow-up completion rate, neglected converts, baptised %, planted %, new this week/month, total members, tracts shared) so that my monthly report writes itself.
- US-LEADER-09: As a unit leader, I can filter dashboards by date, stage and unit, tap a number to drill down, and export within visibility so that I can answer questions on any Sunday.
- US-LEADER-10: As a unit leader, I can assign converts to a parish and to follow-up workers so that every soul has a named shepherd.
- US-LEADER-11: As a unit leader, I can escalate overdue follow-ups (pastor, then area leader) so that neglected converts are acted on.

### 2.3 Soul-winner

- US-WINNER-01: As a Soul-Winner, I can browse the tract library (video, slides, multi-language text in EN/Yoruba/Hausa/Igbo/French/Pidgin) so that I can share the Gospel in the person's language.
- US-WINNER-02: As a Soul-Winner, I can share a tract via WhatsApp/SMS with a trackable link so that shares are counted.
- US-WINNER-03: As a Soul-Winner, I can record a New Decision in 60 seconds on one screen (name, phone, location, decision date) with mandatory consent (consent_given = true + timestamp) so that no decision is lost.
- US-WINNER-04: As a Soul-Winner, I can record a convert offline and have it sync automatically when network returns so that poor connectivity never blocks evangelism.
- US-WINNER-05: As a Soul-Winner, I can see the nearest-parish suggestion for the convert so that the convert is routed to the parish nearest their home.

### 2.4 Follow-up worker

- US-WORKER-01: As a Follow-Up Worker, I receive automatic tasks (Day 1 call within 24h, Day 3 pray, Day 7 visit, weekly after) via push/SMS/email so that I never depend on memory.
- US-WORKER-02: As a Follow-Up Worker, I can mark a task DONE and log the outcome so that my faithfulness is visible to my supervisor.
- US-WORKER-03: As a Follow-Up Worker, I can see my assigned converts and their stage pipeline (New Convert > Believers' Class > Baptismal Class > Baptised > Planted in Parish) with history so that I know the next step for each soul.

### 2.5 Convert

- US-CONVERT-01: As a Convert, I receive a tract on WhatsApp with no app to download and nothing to pay so that I can hear the Gospel easily.
- US-CONVERT-02: As a Convert, I am called within 24 hours by a real person from a nearby parish so that I am shepherded, not a statistic.
- US-CONVERT-03: As a Convert, I give consent before any detail about me is stored, and I can request removal of my data in one tap so that my privacy is respected (NDPR/GDPR).

### 2.6 Member register (all units)

- US-MEMBER-01: As any unit user, I can add, edit, deactivate, import (CSV/Excel) and export members with contacts so that the parish register is complete.
- US-MEMBER-02: As any unit user, I can see total members for my unit (own/direct and including-everything-below) with the same visibility rules as converts.
- US-MEMBER-03: As any unit user, I can promote a convert marked Planted to member in one tap so that the journey ends in membership.
- US-MEMBER-04: As any unit user, I am warned (not blocked) on duplicate phone so that data quality improves without blocking entry.

### 2.7 Cross-cutting

- US-X-01: As any user, I can log in with OTP phone login (email/password for admins), offline-first, multi-language UI, with audit log and consent management.
- US-X-02: As any user, my data is protected by TLS, encryption at rest, encrypted local DB, RBAC + RLS, rate-limited OTP/login, and no personal data in logs/crash reports.

## 3. Non-functional requirements

- Scale: engineered from day one for 40M+ people without rebuild (partitioning of converts by country planned).
- Offline-first: SQLite (drift + SQLCipher) + sync queue with client_uuid idempotency.
- Performance: dashboards and drill-downs must stay fast at national scale (GiST on org_units.path; B-tree on converts.owner_org_unit_id, members.org_unit_id, stage, created_at; unit_stats refreshed incrementally + by background job).
- Security/privacy: consent before storing any convert; NDPR + GDPR; one-tap "remove my data".
- Usability: high contrast, large touch targets, "as easy as WhatsApp"; responsive phone/tablet/desktop with sidebar on Windows.

## 4. Out of scope for Phase 1

Phase 1 delivers requirements, architecture, branding, monorepo, CI and hello-world builds only. Full backend (Phase 2) and core modules (Phase 3) are not built in this phase.

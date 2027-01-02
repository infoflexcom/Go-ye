# Go-Ye — Permission Matrix

Source of truth: `docs/MASTER_SPEC.md` (Access Rules). Enforced in the API AND PostgreSQL Row-Level Security, never only in the UI.
One-line rule: a user sees all records whose unit path equals or descends from their own unit's path (`path <@ user_unit.path`). Never siblings or parents.
Edit and reassign follow the subtree: a leader may edit, and reassign, any convert in their own unit or below (never a sibling, never a parent). Soul winners and follow-up workers keep their own unit's converts and may not reassign. Enforced in the API and PostgreSQL RLS/triggers (migration 024); every change is audited in `convert_audit`.
Every level (Country, Region, Province, Zone, Area, Parish) can ADD new converts directly to its own unit (owner_org_unit_id = own unit).

**After a reassignment (migration 025).** A convert keeps its owner unit. Once a leader moves it to a receiving parish (`assigned_parish_id`) and/or a follow-up worker (`assigned_followup_user_id`):
- the owner unit and every ancestor still see and count it, once, under the owner (roll-up);
- the receiving parish's pastor (a leader role) sees and edits it;
- the follow-up worker sees it and may change its **notes and stage** and complete its own reminders, and nothing else on the decision (an allowlist trigger);
- a parish that is neither the owner nor the receiver cannot see it (404 by the API, filtered by RLS);
- the owner's unit **name** (never its path or ancestor ids) is shown to the receiving parish and the worker.

**Reassignment side effects.** The old worker's open reminders are closed (`cancelled`); done reminders keep their person. A fresh Day 1 call, Day 3 pray and Day 7 visit plan is created for the new worker, dated from the reassignment. The new worker and the receiving parish's pastor each get an **in-app** notification (`GET /notifications`). Push goes through the messaging door (`MessagingService`) with the monthly push quota. It is **not sent** until Firebase credentials are configured (`docs/OWNER_ACTIONS.md` §5); until then the in-app row is the only delivery. `POST /notifications/dispatch` is Admin-only.

## Visibility by level (converts and members)

| Viewer | Sees |
|---|---|
| Parish | All converts/members of its own parish only. |
| Area | All converts/members of every parish under it + the Area's own. |
| Zone | All converts/members of every Area under it (and their parishes) + the Zone's own. |
| Province | Everything under it down to parishes + the Province's own. |
| Region | Everything under it down to parishes + the Region's own. |
| Country | Its whole country + the Country's own converts/members. |
| Admin | Everything. Opens each Country individually; sees total converts per Region under the country, total per country, and global grand total. |

## Role × action matrix

Legend: ✅ allowed · 👁 view-only · ❌ denied · — not applicable.
"Own" = records owned by the viewer's unit. "Subtree" = own + everything below. Edit and reassign apply to the whole subtree for leaders; a sibling or parent record is denied (403).

| Action | ADMIN | COUNTRY_LEADER | REGION_LEADER | PROVINCE_LEADER | ZONE_LEADER | AREA_LEADER | PARISH_PASTOR_ADMIN | SOUL_WINNER | FOLLOWUP_WORKER |
|---|---|---|---|---|---|---|---|---|---|
| Add convert (to own unit) | ✅ (any unit) | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own unit | ✅ own unit* |
| View converts | ✅ all | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ own parish | ✅ own unit + assigned† | ✅ own unit + assigned† |
| Edit convert | ✅ all | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ own unit | ✅ own unit ‡ |
| Reassign convert (parish / follow-up worker) | ✅ any parish or worker | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ❌ | ❌ |
| Add member | ✅ any unit | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own | ❌ | ❌ |
| View members | ✅ all | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ own parish | ❌ | ❌ |
| Edit / deactivate member | ✅ all | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ own parish | ❌ | ❌ |
| View audit trail (convert and member edits, reassignments) | ✅ all (phones masked to last 3 digits) | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| View dashboards | ✅ global + per-country/region | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ own parish | ✅ own unit (limited) | ✅ own unit (limited) |
| Export (PDF/Excel/CSV) | ✅ within visibility | ✅ within visibility | ✅ within visibility | ✅ within visibility | ✅ within visibility | ✅ within visibility | ✅ within visibility | ❌ | ❌ |
| Promote Planted convert → member | ✅ | ✅ own/subtree§ | ✅ own/subtree§ | ✅ own/subtree§ | ✅ own/subtree§ | ✅ own/subtree§ | ✅ own | ❌ | ❌ |
| Manage hierarchy / users | ✅ | ❌ (own unit info only) | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Register this phone's push token (takes over a token last held by another user on sign-in) | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own | ✅ own |
| Read, list, or delete another user's push token | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |

\* Follow-up workers may add converts only where the parish/area permits; default is own unit.
† Soul-winners and follow-up workers see their own unit's records plus converts assigned to them; they never see siblings/parents or other units' subtrees.
‡ Follow-up workers may update stage/outcome on assigned converts; full edit of own-unit records follows parish policy.
§ Promotion is allowed on converts visible in the viewer's subtree; the new member is created in the viewer's own unit (or the convert's assigned parish per policy).

## Enforcement notes

- API checks role + subtree on every request; PostgreSQL RLS policies mirror the same `path <@` rule so direct DB access cannot bypass it.
- Admin drill-down: Global > Country > Regions (each with totals) > Provinces > Zones > Areas > Parishes > individual converts.
- Member edits follow the subtree for leaders (`app_can_edit_member`, migration 025); a member outside it is refused with 403 by the API and by RLS. Every member edit is written to `member_audit`.
- Audit tables (`convert_audit`, `member_audit`) are readable by Admin only, in RLS and in the API (`@Roles('ADMIN')`). The API masks every `phone` in an audit response to its last three digits. Retention is 24 months; see `docs/COMPLIANCE.md` §10.
- Push tokens (`device_tokens`) are owned by one user and protected by RLS (`device_tokens_own`). No role, Admin included, can read, list, update or delete another user's token. The one cross-user step is the takeover in `device_token_register` (migration 027): it acts only for the signed-in caller, never for a user named in its arguments, and writes an audit row (`device_token.takeover`, no token value) on every takeover. The policy itself is not widened.
- Duplicate member phone = warn, not block. Convert consent is mandatory (consent_given must be true) before storing.

## Flutter controls (Slice 3)

These decide what a person is shown. The API and RLS decide what is allowed, and a refused change is shown on the decision or member as a message.

- **Convert Edit:** shown when `ConvertPermissions.canEdit`. Admin, leaders and a soul-winner in the decision's own unit see all fields. A follow-up worker, or the assigned worker, sees stage and notes only.
- **Convert Reassign:** shown to Admin and leaders only (`canReassign`). Soul-winners and follow-up workers never see it.
- **Member Edit:** shown to Admin and leaders (`canEditMembers`). Soul-winners and follow-up workers do not see it.
- **Notifications inbox:** every signed-in role, showing only the person's own notifications.

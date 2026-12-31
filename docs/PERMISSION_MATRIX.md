# Go-Ye — Permission Matrix

Source of truth: `docs/MASTER_SPEC.md` (Access Rules). Enforced in the API AND PostgreSQL Row-Level Security, never only in the UI.
One-line rule: a user sees all records whose unit path equals or descends from their own unit's path (`path <@ user_unit.path`). Never siblings or parents.
Edit and reassign follow the subtree: a leader may edit, and reassign, any convert in their own unit or below (never a sibling, never a parent). Soul winners and follow-up workers keep their own unit's converts and may not reassign. Enforced in the API and PostgreSQL RLS/triggers (migration 024); every change is audited in `convert_audit`.
Every level (Country, Region, Province, Zone, Area, Parish) can ADD new converts directly to its own unit (owner_org_unit_id = own unit).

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
| Edit / deactivate member | ✅ all | ✅ own only | ✅ own only | ✅ own only | ✅ own only | ✅ own only | ✅ own only | ❌ | ❌ |
| View dashboards | ✅ global + per-country/region | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ subtree | ✅ own parish | ✅ own unit (limited) | ✅ own unit (limited) |
| Export (PDF/Excel/CSV) | ✅ within visibility | ✅ within visibility | ✅ within visibility | ✅ within visibility | ✅ within visibility | ✅ within visibility | ✅ within visibility | ❌ | ❌ |
| Promote Planted convert → member | ✅ | ✅ own/subtree§ | ✅ own/subtree§ | ✅ own/subtree§ | ✅ own/subtree§ | ✅ own/subtree§ | ✅ own | ❌ | ❌ |
| Manage hierarchy / users | ✅ | ❌ (own unit info only) | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ |

\* Follow-up workers may add converts only where the parish/area permits; default is own unit.
† Soul-winners and follow-up workers see their own unit's records plus converts assigned to them; they never see siblings/parents or other units' subtrees.
‡ Follow-up workers may update stage/outcome on assigned converts; full edit of own-unit records follows parish policy.
§ Promotion is allowed on converts visible in the viewer's subtree; the new member is created in the viewer's own unit (or the convert's assigned parish per policy).

## Enforcement notes

- API checks role + subtree on every request; PostgreSQL RLS policies mirror the same `path <@` rule so direct DB access cannot bypass it.
- Admin drill-down: Global > Country > Regions (each with totals) > Provinces > Zones > Areas > Parishes > individual converts.
- Duplicate member phone = warn, not block. Convert consent is mandatory (consent_given must be true) before storing.

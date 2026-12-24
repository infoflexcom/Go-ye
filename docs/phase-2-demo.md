# Phase 2 demo — hierarchy, access control, and the Admin drill-down

Phase 2 delivers the backend skeleton: the strict top-down hierarchy
(Admin → Country → Region → Province → Zone → Area → Parish), PostgreSQL RLS that
enforces the same access rule as the API, phone-OTP + password authentication, the
full CRUD surface, an OpenAPI document, and a generated Dart client.

Everything below was run against the local stack this phase ships. Output blocks
are copied from real responses.

> **Access rule (one sentence).** A user reads and writes only records whose unit
> path equals their own unit's path or descends from it (`path <@ user_unit.path`);
> Admin sees everything and drills down per country. Enforced **twice**: by the
> service guard *and* by PostgreSQL RLS, so a bug in one does not open the other.

---

## 0. Start the stack

```bash
# Postgres on localhost:5433 (any PostgreSQL 14+ with ltree + pgcrypto works)
cd apps/api
cp .env.example .env          # set DATABASE_URL / DATABASE_ADMIN_URL / JWT_SECRET

npm ci
npm run db:migrate            # DDL runs as the owner role
npm run db:seed               # Admin + 2 countries + 2 regions/…/2 parishes per country
npm run db:seed -- --bulk=10000   # optional: 10,000 extra converts + members

npm run start:dev             # API on :3000, docs at /docs, spec at /openapi.json
```

Seed result on a freshly migrated database (verified from SQL, not from the API):

| Check | Result |
| --- | --- |
| Units | 126 — 2 countries, 4 regions, 8 provinces, 16 zones, 32 areas, 64 parishes |
| Users | 255 — Admin + one leader per unit + soul winners / follow-up workers per parish |
| Converts / members | 252 / 252 (every unit owns ≥ 2 of each) |
| `unit_stats` rows | 126 (one per unit) |
| Cache drift | 0 rows differ from live counts |
| `--bulk=10000` | 10,252 converts + 10,252 members in ~1.5 s |

Two database roles, by design:

* `goye_app` — the API. `NOSUPERUSER NOBYPASSRLS`, so RLS applies to it.
* `postgres` (owner) — migrations, seeding, and the test fixture / SQL ground truth.

```bash
export API=http://localhost:3000
```

---

## 1. Log in at every level

### Admin — email + password

```bash
curl -s -X POST $API/auth/login -H 'content-type: application/json' -d '{
  "email": "admin@goye.test", "password": "GoYeAdminPass2026" }'
```

```json
{
  "accessToken": "eyJhbGciOiJIUzI1NiIs...",
  "refreshToken": "iKo6Q6rlcx2lrTPEWTRp...",
  "expiresIn": 900,
  "user": { "id": "e7fcac37-…", "name": "HQ Administrator", "phone": null,
            "email": "admin@goye.test", "role": "ADMIN", "orgUnitId": null }
}
```

### Leaders — phone + OTP (SMS is mocked in dev)

```bash
# 1) ask for a code (the number must belong to an active account)
curl -s -X POST $API/auth/otp/request -H 'content-type: application/json' \
  -d '{"phone": "+234810000183"}'
# {"sent":true,"expiresInSeconds":600}

# 2) read the code from the API log — the mock provider prints it
#    [MockSmsProvider] [MOCK SMS] to=+234810000183 code=047653
#    Twilio/Termii replace this behind the same interface in Phase 4.

# 3) exchange it for tokens
curl -s -X POST $API/auth/otp/verify -H 'content-type: application/json' \
  -d '{"phone": "+234810000183", "code": "047653"}'
```

Rules the endpoint enforces (covered by tests):

* A code is **single use**; replaying it is `401`.
* Expired code → `401 Code expired.`; 5 wrong tries → `401 Too many attempts.`
* An unknown number returns the same `{"sent":true}` and sends nothing, so the
  endpoint cannot be used to enumerate staff numbers.
* Rate limited: 5 codes / 10 min / IP, 10 verifications / 10 min (both env-tunable).

```bash
export ADMIN_TOKEN=…     # accessToken from above
export PARISH_TOKEN=…    # a parish leader's accessToken
```

---

## 2. Parish level — own parish only, siblings blocked

```bash
curl -s $API/stats/me -H "authorization: Bearer $PARISH_TOKEN"
```

```json
{
  "unitId": "1d9d8ff3-39a6-41cc-845d-81b3e48c2d96",
  "level": "parish",
  "name": "Parish 2 Area 1",
  "path": "1bac3394_…​.1d9d8ff3_39a6_41cc_845d_81b3e48c2d96",
  "directConverts": 2,
  "totalConverts": 2,
  "directMembers": 2,
  "totalMembers": 2,
  "byStage": { "New Convert": 1, "Planted in Parish": 1 }
}
```

`direct*` is what this unit registered itself; `total*` includes everything below.
For a parish they are equal — that is the point of the comparison.

```bash
curl -s "$API/converts?pageSize=3" -H "authorization: Bearer $PARISH_TOKEN"
```

```text
total 2 page 1 pageSize 3
 - Esther Adebayo    New Convert        Parish 2 Area 1
 - Bola Olawale      Planted in Parish  Parish 2 Area 1
```

**The sibling parish is invisible.** Writing into it is refused by RLS (`42501`),
which the API reports honestly as `403` — never a `500`:

```bash
curl -s -X POST $API/converts -H "authorization: Bearer $PARISH_TOKEN" \
  -H 'content-type: application/json' -d '{
    "fullName": "Blocked", "consentGiven": true,
    "ownerOrgUnitId": "<sibling parish id>" }'
```

```json
{ "statusCode": 403, "error": "Forbidden", "message": "This unit is outside your scope." }
```

Consent is mandatory before a person is stored — both `false` and a missing field
are rejected at the boundary:

```bash
curl -s -X POST $API/converts -H "authorization: Bearer $PARISH_TOKEN" \
  -H 'content-type: application/json' -d '{
    "fullName": "No Consent", "ownerOrgUnitId": "<own parish id>" }'
# 400  consentGiven must be true — consent is mandatory
```

---

## 3. Area, Zone, Province, Region, Country — the same call, wider scope

`GET /stats/me` answers for whoever is signed in. What changes is only the scope:

| Level | Sees | Does **not** see |
| --- | --- | --- |
| Parish | its own converts + members | the sibling parish |
| Area | its parishes + its own register | the sibling area |
| Zone | every area/parish below + its own | the sibling zone |
| Province | every zone below + its own | the sibling province |
| Region | every province below + its own | the sibling region |
| Country | its whole country | the other country |
| Admin | everything | — |

Every level can **create in its own unit** and nowhere else:

```bash
# works: the caller's own unit
curl -s -X POST $API/converts -H "authorization: Bearer $PARISH_TOKEN" \
  -H 'content-type: application/json' -d '{
    "fullName": "New Believer", "phone": "+2348011112222",
    "consentGiven": true, "ownerOrgUnitId": "<own parish id>" }'
# 201

# refused: a parent unit, a sibling, or another country
# 403 "This unit is outside your scope."
```

Editing follows the same rule: an update is applied only to rows the caller can
already see, and a row outside scope is a `404` (not a `403`) so the API never
confirms that a record exists elsewhere.

---

## 4. Admin drill-down — per-country, per-region, grand total

```bash
curl -s $API/admin/summary -H "authorization: Bearer $ADMIN_TOKEN"
```

```json
{
  "countries": [
    { "countryId": "31208a77-…", "name": "Country A", "regionCount": 2,
      "directConverts": 2, "totalConverts": 19, "directMembers": 1, "totalMembers": 11 },
    { "countryId": "c70ef4f9-…", "name": "Country B", "regionCount": 1,
      "directConverts": 0, "totalConverts": 0,  "directMembers": 0, "totalMembers": 0 }
  ],
  "regions": [ { "regionId": "…", "name": "Region A1", "countryName": "Country A",
                 "totalConverts": 17 } ],
  "byStage": [ { "stage": "New Convert", "count": 16 }, { "stage": "Baptised", "count": 3 } ],
  "totalConverts": 19, "totalMembers": 11, "totalUnits": 14, "totalUsers": 11,
  "convertsThisWeek": 19
}
```

One country in detail — note that the country carries its **own** totals, so a
drill-down screen needs no second request:

```bash
curl -s $API/admin/countries/<countryId>/regions -H "authorization: Bearer $ADMIN_TOKEN"
```

```json
{
  "country": { "id": "31208a77-…", "name": "Country A",
               "directConverts": 2, "totalConverts": 19, "totalMembers": 11 },
  "regions": [
    { "regionId": "c73874ba-…", "name": "Region A1", "provinceCount": 1,
      "directConverts": 2, "totalConverts": 17, "totalMembers": 10 },
    { "regionId": "59f1341e-…", "name": "Region A2", "provinceCount": 0,
      "directConverts": 0, "totalConverts": 0,  "totalMembers": 0 }
  ],
  "totals": { "directConverts": 2, "totalConverts": 19, "totalMembers": 11 }
}
```

The arithmetic is checked against SQL ground truth by the test suite (hierarchy
test 7), not by trusting the API:

```sql
-- region totals must sum to the country total
SELECT sum(total_converts) FROM unit_stats
 WHERE unit_id IN (SELECT id FROM org_units WHERE level = 'region' AND parent_id = $country);
```

Drill down one more step with the generic tree endpoints:

```bash
curl -s "$API/org-units/<countryId>/children" -H "authorization: Bearer $ADMIN_TOKEN"
curl -s "$API/org-units/<regionId>/stats"     -H "authorization: Bearer $ADMIN_TOKEN"
```

```json
{ "level": "area", "name": "Area A1P1Z1A1",
  "directConverts": 2, "totalConverts": 11, "directMembers": 1, "totalMembers": 7 }
```

---

## 5. Moving a unit updates everything immediately

A move is the one operation that can silently corrupt a hierarchy, so it rewrites
the whole subtree's ltree paths and refreshes roll-ups **in the same transaction**.
No cache to bust, no job to wait for.

```bash
# Admin moves a parish from Country A to Country B
curl -s -X PATCH $API/org-units/<parishId>/move -H "authorization: Bearer $ADMIN_TOKEN" \
  -H 'content-type: application/json' -d '{ "parentId": "<parish in Country B>" }'
# 200 with the unit's NEW path

# immediately afterwards:
curl -s $API/admin/summary -H "authorization: Bearer $ADMIN_TOKEN"
# Country A's totalConverts dropped by the parish's converts,
# Country B's rose by the same amount

curl -s "$API/converts" -H "authorization: Bearer $PARISH_TOKEN"   # 403 / empty lookups
# the parish leader now sees records under the new parent chain only
```

Invalid moves are refused before they touch the tree (`400`):

| Attempt | Response |
| --- | --- |
| a country under another country | `400 A country is a root unit and cannot be moved.` |
| a unit under itself | `400 A unit cannot be its own parent.` |
| a unit under its own descendant | `400 A unit cannot be moved under its own descendant.` |
| a parish under a zone (skipping area) | `400 … exactly one level below its parent …` |

---

## 6. Member roll-up uses the same rule as converts

```bash
curl -s $API/stats/me -H "authorization: Bearer $AREA_TOKEN"
```

```json
{ "level": "area", "name": "Area A1P1Z1A1",
  "directConverts": 2, "totalConverts": 11,
  "directMembers": 1, "totalMembers": 7 }
```

`totalMembers` = the area's own register + both parishes below; `directMembers` is
the area's own only. A duplicate phone is a **warning, not a block** — the clerk is
told, the member is still registered:

```bash
curl -s -X POST $API/members -H "authorization: Bearer $PARISH_TOKEN" \
  -H 'content-type: application/json' -d '{
    "fullName": "Twin Phone", "phone": "+2348222222222",
    "orgUnitId": "<own parish id>" }'
# 201 … "warning": "Another member already has this phone number."
```

---

## 7. The convert pipeline

`New Convert → Believers' Class → Baptismal Class → Baptised → Planted in Parish → member`

```bash
curl -s -X PATCH $API/converts/<id> -H "authorization: Bearer $PARISH_TOKEN" \
  -H 'content-type: application/json' -d '{ "stage": "Baptised" }'

curl -s $API/converts/<id>/history -H "authorization: Bearer $PARISH_TOKEN"
# [{ "from_stage": "Baptismal Class", "to_stage": "Baptised", "created_at": "…" }]

# only a "Planted in Parish" convert can be promoted, and only once
curl -s -X POST $API/converts/<id>/promote -H "authorization: Bearer $PARISH_TOKEN" \
  -H 'content-type: application/json' -d '{ "department": "Ushering" }'
# 201 { "id": …, "full_name": …, "org_unit_id": …, "promoted_from_convert_id": … }

# a second promotion: 400 "This convert has already been promoted to a member."
```

Stage history is written by a database trigger (`converts_stage_history`), so it is
recorded even if a future code path forgets to.

---

## 8. Errors are honest

| Situation | Status | Body |
| --- | --- | --- |
| no / bad token | 401 | `Missing bearer token.` |
| wrong role (e.g. leader → `/admin/*`) | 403 | `Requires role: ADMIN` |
| row outside scope | 404 | `Convert not found, or not in your editable scope.` |
| insert outside scope (RLS `42501`) | 403 | `This unit is outside your scope.` |
| duplicate unique value (`23505`) | 409 | `Duplicate value` + detail |
| hierarchy rule (`23514`) | 400 | the rule's own message |
| validation | 400 | `["code must be exactly 6 digits"]` |
| unexpected | 500 | `Internal server error` (details logged, never returned) |

---

## 9. The generated Dart client

```bash
cd apps/api && npm run openapi          # writes apps/api/openapi.json (26 paths, 37 schemas)
python3 tools/gen_dart_client.py        # writes packages/shared/lib/**
cd packages/shared && dart analyze      # must be clean
```

```dart
import 'package:goye_api/goye_api.dart';

final api = ApiClient(baseUrl: 'https://api.goye.example');

final otp = await api.authControllerRequestOtp(
  body: RequestOtpDto(phone: '+234810000183'),
);

final session = await api.authControllerVerifyOtp(
  body: VerifyOtpDto(phone: '+234810000183', code: '047653'),
);
api.bearerToken = session.data.accessToken;

final dashboard = await api.statsControllerMe();          // ApiResponse<UnitStatsModel>
print('${dashboard.data.directConverts} here, ${dashboard.data.totalConverts} in my scope');

final page = await api.convertsControllerList(pageSize: 25);
for (final c in page.data.data) {
  print('${c.fullName} — ${c.stage} (${c.ownerUnitName})');
}
```

The client is generated from the OpenAPI document the API emits about itself, so it
cannot describe an endpoint that does not exist. CI re-runs both generators and
fails if the committed output drifts.

---

## 10. Prove it

```bash
cd apps/api

# business rules, no database (71 tests)
npm run test:unit

# real Postgres: hierarchy 1-11 + every route (34 tests) + coverage gate
export DATABASE_URL=postgresql://goye_app:goye_app@localhost:5433/goye
export DATABASE_ADMIN_URL=postgresql://postgres:postgres@localhost:5433/goye
npm run test:hierarchy
npm run test:cov
```

Latest run:

```text
test:hierarchy   34 passed, 34 total
test:unit        71 passed, 71 total
test:cov         Statements 84.74% | Branches 75.74% | Functions 85.88% | Lines 85.84%
```

The hierarchy suite asserts against **raw SQL ground truth**, never against the API's
own numbers, and the app under test connects as `goye_app` so RLS is really on (a
superuser connection silently bypasses it — that mistake is documented in
`docs/DECISIONS.md`).

---

## What Phase 2 does **not** include

Deferred to later phases, by design: SMS/email delivery (Twilio/Termii), push
notifications (FCM), offline sync (drift/SQLCipher), the Flutter screens that call
this client, reports/exports, tracts and follow-up task endpoints (tables and RLS
are in place), and deployment tooling.

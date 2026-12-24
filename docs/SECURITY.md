# Security posture — Go-Ye

What protects the data, what each control actually stops, and what is deliberately
not done yet. Written for two readers: the operator who deploys this API, and the
assessor who asks "what happens if…".

Phase 4.4 built the controls in this document; earlier phases built the tenant
boundary they depend on.

---

## 1. Tenancy and authorisation

| Layer | Control | Where |
|---|---|---|
| Request | JWT bearer token, 15-minute access tokens, rotating refresh tokens | `src/auth/*` |
| Request | Three global guards, in order: authenticate → authorise by role → scope to unit subtree | `src/auth/guards.ts` |
| Query | PostgreSQL Row-Level Security on every tenant table; `app.user_id` set per transaction with `SET LOCAL` | `src/db/migrations/003_rls.sql`, `src/db/db.service.ts` |
| Write | RLS `WITH CHECK` policies — a write outside the caller's subtree is refused by the database, not just by Nest | `003_rls.sql` |
| Connection | The API connects as `goye_app` (`NOSUPERUSER NOBYPASSRLS`); the owner role is used only for migrations and pre-auth lookups | `src/db/db.service.ts` |

The point of doing it twice is that a missing `asUser` call, a new endpoint with a
handler bug, or a raw query that forgets a `WHERE` still returns **zero rows**
rather than the whole church. `test/hierarchy/security.e2e-spec.ts` asserts exactly
that: a connection with no identity reads 0 rows from `converts`, `members`,
`consent_events` and `users`.

The privileged connection (`asSystem`) is limited to authentication primitives —
find a user by email or phone, read an OTP code, write a refresh token. Those
handlers return no domain data. Reviewing a new `asSystem` call site is the highest
value code review in this repository.

## 2. Authentication

- **Password accounts (Admin).** `bcrypt`, cost 12. Minimum length is enforced by
  DTO validation; `min_password_length` is published in `security_settings`.
- **OTP accounts (everyone else).** 6-digit code, hashed at rest, single use, 10
  minute TTL, 5 attempts, rate limited per IP.
- **Lockout.** Five failed password attempts lock the account for 15 minutes. The
  counter and the deadline live in the `users` row, not in memory:

  | Naive approach | What goes wrong |
  |---|---|
  | In-memory counter per process | A restart clears it; two API instances each allow five more tries |
  | Lock in Redis only | Survives restart but not a Redis flush, and adds a dependency to the login path |
  | **DB column (chosen)** | Survives restart, shared by every instance, visible to an Admin in the same query that finds the user |

  The lockout is checked **before** the bcrypt comparison, so a locked account does
  not spend 100 ms of CPU per guess. A correct password after the lock expires
  clears the counter — a typo-prone user is not left one failure from the next lock.
  An Admin can clear a lock (`POST /security/users/{id}/unlock`) after identifying
  the person offline, and the trail records who did it.
- **No account enumeration.** An unknown email and a wrong password return the same
  401. A locked account returns 403 with a message that names the lock but not the
  attempt count.
- **Tokens.** `JWT_SECRET` must be ≥ 32 characters and must not be the development
  default; the process refuses to start in production otherwise. Refresh tokens are
  stored as SHA-256 hashes and rotated on use.

## 3. The audit trail

`audit_logs` records who did what to whom, with a **closed set** of action names
(`AuditAction` in `src/common/audit.service.ts`) so nothing free-forms a string.

Recorded: sign-in success and failure, lockouts and unlocks, single-record reads of
a convert or member, exports (as disclosures), erasures, consent withdrawal, role
changes.

**Not recorded (D-30): list endpoints.** A parish register with 200 rows would
write 200 audit rows per screen — turning the audit log into a second copy of the
personal data with worse protection, and answering a question nobody asks. The
question that matters is "who opened *this* person's record", and the single-record
path answers it. `security.e2e-spec.ts` asserts that listing writes nothing.

Audit writes never fail a request: a failure is logged at error level and counted
(`AuditService.auditFailures`), because refusing to show a pastor a record because
the log is full is the wrong trade. The counter is the alerting hook.

Reads of one record are audited **inside** the read transaction. An audit row
written afterwards cannot prove the read happened if the process dies in between.

## 4. Transport and headers

- `helmet` on every response: `X-Content-Type-Options: nosniff`, frame denial,
  referrer policy, HSTS when the request arrives over TLS. CSP is **off
  deliberately**: the API returns JSON only, and a CSP on JSON responses suggests a
  defence that is not there. The Flutter clients are native, so there is no HTML
  surface to protect.
- `TRUST_PROXY` is honoured so `X-Forwarded-For` is read only when a proxy is
  actually in front. Getting this wrong is how every rate limit collapses into one
  bucket shared by all users.
- CORS is an explicit origin list in production (`CORS_ORIGINS`); `*` is a
  development convenience only, because reflecting any origin lets a malicious page
  call the API with a signed-in user's credentials. Native clients send no
  `Origin` and are unaffected.

## 5. Refusing to start

`assertConfiguration()` runs before the HTTP server listens. In production these are
**fatal**:

| Problem | Why fatal |
|---|---|
| `JWT_SECRET` unset, the dev default, or shorter than 32 chars | Every token in the system is forgeable |
| `DATABASE_URL` connecting as `postgres` | A superuser silently bypasses every RLS policy |
| `DATABASE_ADMIN_URL` unset | Nobody can sign in |

Non-fatal warnings in production: `TRUST_PROXY` unset behind a proxy,
`CORS_ORIGINS=*`. In development and CI the same problems are warnings, because the
same code has to boot on a laptop. The current state is also readable at runtime
from `GET /security/settings`, so a failed deploy can be diagnosed without the boot
log.

## 6. Dependencies

`npm audit --omit=dev` (the runtime surface):

| Finding | State |
|---|---|
| `multer` DoS family | **Fixed** — pinned to 2.5.0 via an `overrides` entry |
| `qs` DoS family | **Fixed** — pinned to 6.17.1 |
| `lodash` code injection / prototype pollution | **Fixed** — pinned to 4.18.1 |
| `js-yaml` quadratic CPU | **Fixed** — pinned to 4.3.3 |
| `body-parser` DoS | **Fixed** — pinned to 1.20.9 |
| 5 moderate findings | Remain; all resolve only by moving `@nestjs/*` to a new major (12.x). Tracked, not forced |

`body-parser`, `lodash` and `js-yaml` are pinned by `overrides` rather than by
upgrading their parents: the parents are Nest 10, and a major Nest upgrade is a
Phase 6 change that deserves its own gate, not a patch release. The remaining
Nest-12 upgrade is the one dependency task that should be scheduled.

The dev surface (`npm audit` without `--omit=dev`) still reports findings inside
`@nestjs/cli`'s own tooling (`glob`, `picomatch`, `tmp`). Those run at build time on
a CI runner, never in production, and are not reachable from a request.

## 7. Deliberate gaps

| Gap | Why it is acceptable now | When it must close |
|---|---|---|
| Device store is not SQLCipher-encrypted | The store holds a token and a cache; Android/iOS app-sandboxing applies. Documented in `docs/COMPLIANCE.md` §4.5 | Before a public store release with real congregation data |
| No MFA for Admin accounts | Admin passwords are long, lockout is in force, and OTP is already the second channel the product uses | Before Phase 6 rollout to more than one country |
| Media uploads are scanned for type but not for malware | No user-facing upload endpoint is exposed yet | When evidence photos land |
| Audit log is written by the API, not by the database | RLS protects it; a DB trigger cannot know which endpoint handled the request | Revisit if a compliance review asks for trigger-level capture |

## 8. What an operator must set

```bash
NODE_ENV=production
JWT_SECRET=<48 random bytes, e.g. openssl rand -base64 48>
DATABASE_URL=postgresql://goye_app:<password>@db:5432/goye
DATABASE_ADMIN_URL=postgresql://goye_owner:<password>@db:5432/goye
TRUST_PROXY=1                      # if behind a load balancer
CORS_ORIGINS=https://app.example  # explicit list, never *
```

The API refuses to start if the first three are wrong. See `apps/api/.env.example`
for the full list.

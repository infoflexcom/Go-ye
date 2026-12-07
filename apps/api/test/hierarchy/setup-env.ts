// Test environment defaults. Overridable so CI can point at its own service.
// The API (and therefore RLS) runs as the restricted role.
process.env.DATABASE_URL =
  process.env.TEST_DATABASE_URL ??
  'postgresql://goye_app:goye_app@localhost:5433/goye';
// Privileged connection used ONLY by authentication lookups (see DbService).
process.env.DATABASE_ADMIN_URL =
  process.env.TEST_ADMIN_DATABASE_URL ??
  'postgresql://postgres:postgres@localhost:5433/goye';
process.env.JWT_SECRET = process.env.JWT_SECRET ?? 'test-jwt-secret';
process.env.WRITE_OPENAPI = 'false';
process.env.SEED_ADMIN_PASSWORD = 'GoYeAdminPass2026';

// Fixture identity: the app runs as `goye_app`, which cannot see the user table
// without a context, so the admin's id is fixed here and the fixture creates the
// admin with exactly this primary key.
process.env.TEST_ADMIN_ID =
  process.env.TEST_ADMIN_ID ?? '00000000-0000-4000-8000-000000000001';
// The suite logs in every role from one IP; keep production limits strict and
// raise only the test budget (a separate test asserts the limit still exists).
process.env.RATE_LIMIT_OTP_REQUEST = '200';
process.env.RATE_LIMIT_OTP_VERIFY = '200';
process.env.RATE_LIMIT_LOGIN = '200';

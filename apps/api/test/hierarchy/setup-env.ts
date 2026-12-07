// Test environment. Precedence: an explicit TEST_* override (for a one-off
// database), then whatever the environment already provides (CI service,
// docker-compose, an exported .env), and only then the local sandbox default.
// Ignoring a provided DATABASE_URL is how CI ended up pointing at :5433 and
// failing every test with a connection error while migrations succeeded.
const DEFAULT_APP_URL = 'postgresql://goye_app:goye_app@localhost:5433/goye';
const DEFAULT_ADMIN_URL = 'postgresql://postgres:postgres@localhost:5433/goye';

process.env.DATABASE_URL =
  process.env.TEST_DATABASE_URL ?? process.env.DATABASE_URL ?? DEFAULT_APP_URL;
// Privileged connection used ONLY by authentication lookups (see DbService).
process.env.DATABASE_ADMIN_URL =
  process.env.TEST_ADMIN_DATABASE_URL ??
  process.env.DATABASE_ADMIN_URL ??
  DEFAULT_ADMIN_URL;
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

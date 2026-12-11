-- Runs once, on an empty volume, before the API container starts.
--
-- The API connects as `goye_app`: NOSUPERUSER and NOBYPASSRLS so every RLS
-- policy applies to it. `goye` (the compose owner) runs migrations and seeding.
-- Without this role the API container cannot log in, and if it connected as the
-- owner instead, row-level security would be silently bypassed.
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'goye_app') THEN
    CREATE ROLE goye_app LOGIN PASSWORD 'goye_app' NOSUPERUSER NOBYPASSRLS;
  END IF;
END $$;

GRANT ALL ON SCHEMA public TO goye_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO goye_app;
ALTER DEFAULT PRIVILEGES IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO goye_app;

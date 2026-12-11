-- 001_init.sql
-- Go-Ye core schema: ltree hierarchy, converts, members, follow-up, tracts, audit.
-- Idempotent-ish: guarded by the migration runner (see migrate.ts), which records
-- applied filenames in schema_migrations.

CREATE EXTENSION IF NOT EXISTS ltree;
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- ---------------------------------------------------------------- enums
DO $$ BEGIN
  CREATE TYPE org_level AS ENUM ('country','region','province','zone','area','parish');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE user_role AS ENUM (
    'ADMIN','COUNTRY_LEADER','REGION_LEADER','PROVINCE_LEADER',
    'ZONE_LEADER','AREA_LEADER','PARISH_PASTOR_ADMIN','SOUL_WINNER','FOLLOWUP_WORKER'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE convert_stage AS ENUM (
    'New Convert','Believers'' Class','Baptismal Class','Baptised','Planted in Parish'
  );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE convert_status AS ENUM ('active','inactive','removed');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE task_kind AS ENUM ('call','pray','visit','weekly');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE task_status AS ENUM ('pending','done','overdue','escalated','cancelled');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
  CREATE TYPE media_type AS ENUM ('video','slides','text');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- ---------------------------------------------------------------- org_units
CREATE TABLE IF NOT EXISTS org_units (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  parent_id     uuid REFERENCES org_units(id) ON DELETE RESTRICT,
  level         org_level NOT NULL,
  name          text NOT NULL,
  code          text,
  path          ltree NOT NULL,
  address       text,
  lat           double precision,
  lng           double precision,
  leader_name   text,
  leader_phone  text,
  is_active     boolean NOT NULL DEFAULT true,
  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT org_units_root_only_country CHECK (
    (parent_id IS NULL AND level = 'country') OR (parent_id IS NOT NULL AND level <> 'country')
  )
);

CREATE UNIQUE INDEX IF NOT EXISTS org_units_path_uniq ON org_units (path);
CREATE INDEX IF NOT EXISTS org_units_path_gist ON org_units USING gist (path);
CREATE INDEX IF NOT EXISTS org_units_parent_idx ON org_units (parent_id);
CREATE INDEX IF NOT EXISTS org_units_level_idx ON org_units (level);

-- ---------------------------------------------------------------- users
CREATE TABLE IF NOT EXISTS users (
  id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name           text NOT NULL,
  phone          text UNIQUE,
  email          text UNIQUE,
  password_hash  text,
  role           user_role NOT NULL,
  org_unit_id    uuid REFERENCES org_units(id) ON DELETE RESTRICT,
  language       text NOT NULL DEFAULT 'EN',
  is_active      boolean NOT NULL DEFAULT true,
  last_login_at  timestamptz,
  created_at     timestamptz NOT NULL DEFAULT now(),
  updated_at     timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT users_admin_has_no_unit CHECK (
    (role = 'ADMIN' AND org_unit_id IS NULL) OR (role <> 'ADMIN' AND org_unit_id IS NOT NULL)
  ),
  CONSTRAINT users_login_identifier CHECK (phone IS NOT NULL OR email IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS users_org_unit_idx ON users (org_unit_id);
CREATE INDEX IF NOT EXISTS users_role_idx ON users (role);

-- OTP challenges (phone login). Codes are stored hashed.
CREATE TABLE IF NOT EXISTS otp_codes (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  phone       text NOT NULL,
  code_hash   text NOT NULL,
  expires_at  timestamptz NOT NULL,
  consumed_at timestamptz,
  attempts    integer NOT NULL DEFAULT 0,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS otp_codes_phone_idx ON otp_codes (phone, created_at DESC);

CREATE TABLE IF NOT EXISTS refresh_tokens (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash  text NOT NULL UNIQUE,
  expires_at  timestamptz NOT NULL,
  revoked_at  timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS refresh_tokens_user_idx ON refresh_tokens (user_id);

-- ---------------------------------------------------------------- converts
CREATE TABLE IF NOT EXISTS converts (
  id                         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  full_name                  text NOT NULL,
  phone                      text,
  gender                     text,
  age_range                  text,
  address                    text,
  decision_date              date NOT NULL DEFAULT CURRENT_DATE,
  language                   text NOT NULL DEFAULT 'EN',
  notes                      text,
  consent_given              boolean NOT NULL,
  consent_timestamp          timestamptz,
  registered_by_user_id      uuid REFERENCES users(id) ON DELETE SET NULL,
  owner_org_unit_id          uuid NOT NULL REFERENCES org_units(id) ON DELETE RESTRICT,
  assigned_parish_id         uuid REFERENCES org_units(id) ON DELETE SET NULL,
  assigned_followup_user_id  uuid REFERENCES users(id) ON DELETE SET NULL,
  stage                      convert_stage NOT NULL DEFAULT 'New Convert',
  status                     convert_status NOT NULL DEFAULT 'active',
  client_uuid                uuid UNIQUE,
  created_at                 timestamptz NOT NULL DEFAULT now(),
  updated_at                 timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT converts_consent_required CHECK (consent_given = true),
  CONSTRAINT converts_consent_timestamp_present CHECK (consent_timestamp IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS converts_owner_unit_idx ON converts (owner_org_unit_id);
CREATE INDEX IF NOT EXISTS converts_assigned_parish_idx ON converts (assigned_parish_id);
CREATE INDEX IF NOT EXISTS converts_stage_idx ON converts (stage);
CREATE INDEX IF NOT EXISTS converts_created_idx ON converts (created_at DESC);
CREATE INDEX IF NOT EXISTS converts_phone_idx ON converts (phone);

-- ---------------------------------------------------------------- members
CREATE TABLE IF NOT EXISTS members (
  id                        uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  full_name                 text NOT NULL,
  phone                     text,
  email                     text,
  gender                    text,
  date_of_birth             date,
  address                   text,
  marital_status            text,
  department                text,
  date_joined               date,
  is_active                 boolean NOT NULL DEFAULT true,
  org_unit_id               uuid NOT NULL REFERENCES org_units(id) ON DELETE RESTRICT,
  promoted_from_convert_id  uuid REFERENCES converts(id) ON DELETE SET NULL,
  client_uuid               uuid UNIQUE,
  created_at                timestamptz NOT NULL DEFAULT now(),
  updated_at                timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS members_org_unit_idx ON members (org_unit_id);
CREATE INDEX IF NOT EXISTS members_phone_idx ON members (phone);

-- ---------------------------------------------------------------- follow-up
CREATE TABLE IF NOT EXISTS followup_tasks (
  id                uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  convert_id        uuid NOT NULL REFERENCES converts(id) ON DELETE CASCADE,
  assigned_user_id  uuid REFERENCES users(id) ON DELETE SET NULL,
  kind              task_kind NOT NULL,
  due_at            timestamptz NOT NULL,
  status            task_status NOT NULL DEFAULT 'pending',
  outcome           text,
  completed_at      timestamptz,
  created_at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS followup_tasks_convert_idx ON followup_tasks (convert_id);
CREATE INDEX IF NOT EXISTS followup_tasks_due_idx ON followup_tasks (status, due_at);

CREATE TABLE IF NOT EXISTS followup_logs (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  convert_id         uuid NOT NULL REFERENCES converts(id) ON DELETE CASCADE,
  task_id            uuid REFERENCES followup_tasks(id) ON DELETE SET NULL,
  logged_by_user_id  uuid REFERENCES users(id) ON DELETE SET NULL,
  outcome            text NOT NULL,
  notes              text,
  created_at         timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS followup_logs_convert_idx ON followup_logs (convert_id);

CREATE TABLE IF NOT EXISTS stage_history (
  id                   uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  convert_id           uuid NOT NULL REFERENCES converts(id) ON DELETE CASCADE,
  from_stage           convert_stage,
  to_stage             convert_stage NOT NULL,
  changed_by_user_id   uuid REFERENCES users(id) ON DELETE SET NULL,
  created_at           timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS stage_history_convert_idx ON stage_history (convert_id);

-- ---------------------------------------------------------------- tracts
CREATE TABLE IF NOT EXISTS tracts (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title         text NOT NULL,
  language      text NOT NULL DEFAULT 'EN',
  media_type    media_type NOT NULL DEFAULT 'text',
  media_url     text,
  body          text,
  is_active     boolean NOT NULL DEFAULT true,
  created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS tract_shares (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tract_id         uuid NOT NULL REFERENCES tracts(id) ON DELETE CASCADE,
  shared_by_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
  channel          text NOT NULL DEFAULT 'whatsapp',
  trackable_link   text,
  org_unit_id      uuid NOT NULL REFERENCES org_units(id) ON DELETE RESTRICT,
  created_at       timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS tract_shares_unit_idx ON tract_shares (org_unit_id);

-- ---------------------------------------------------------------- audit / sync / stats
CREATE TABLE IF NOT EXISTS audit_logs (
  id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  actor_user_id  uuid REFERENCES users(id) ON DELETE SET NULL,
  action         text NOT NULL,
  entity         text,
  entity_id      uuid,
  details        jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS audit_logs_created_idx ON audit_logs (created_at DESC);

CREATE TABLE IF NOT EXISTS sync_events (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  client_uuid  uuid,
  user_id      uuid REFERENCES users(id) ON DELETE SET NULL,
  entity       text NOT NULL,
  payload_hash text,
  created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS unit_stats (
  unit_id          uuid PRIMARY KEY REFERENCES org_units(id) ON DELETE CASCADE,
  direct_converts  integer NOT NULL DEFAULT 0,
  total_converts   integer NOT NULL DEFAULT 0,
  direct_members   integer NOT NULL DEFAULT 0,
  total_members    integer NOT NULL DEFAULT 0,
  by_stage         jsonb NOT NULL DEFAULT '{}'::jsonb,
  refreshed_at     timestamptz NOT NULL DEFAULT now()
);

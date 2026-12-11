-- 015_privacy.sql
-- Privacy & compliance (Phase 4.3): consent history, erasure requests and the
-- retention bookkeeping NDPR art. 2.11 / GDPR art. 5(1)(e) ask for.
--
-- Design note that matters for the audit: erasure ANONYMISES the person in place
-- rather than deleting the row. A DELETE would silently change every ancestor's
-- convert count (a Country leader's total falling by one is not a privacy win,
-- it is a reporting defect) and would take the follow-up history with it via
-- ON DELETE CASCADE. Anonymising keeps the counts honest and removes every
-- identifying field, which is what the data subject asked for.

-- ---------------------------------------------------------------- consent log
-- One row per consent event, never updated: grant, withdraw, re-grant. The
-- converts row keeps the current state; this keeps the story, which is what a
-- regulator asks for ("show me when she agreed and what she agreed to").
CREATE TABLE IF NOT EXISTS consent_events (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entity        text NOT NULL CHECK (entity IN ('converts', 'members')),
  entity_id     uuid NOT NULL,
  action        text NOT NULL CHECK (action IN ('granted', 'withdrawn', 'reaffirmed')),
  -- The exact wording shown at the time. Consent to text A is not consent to
  -- text B, so the wording is stored, not referenced.
  text_version  text NOT NULL,
  actor_user_id uuid REFERENCES users(id) ON DELETE SET NULL,
  created_at    timestamptz NOT NULL DEFAULT now(),
  note          text
);

CREATE INDEX IF NOT EXISTS consent_events_entity_idx
  ON consent_events (entity, entity_id, created_at DESC);

-- ------------------------------------------------------------ erasure requests
CREATE TABLE IF NOT EXISTS erasure_requests (
  id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entity         text NOT NULL CHECK (entity IN ('converts', 'members')),
  entity_id      uuid NOT NULL,
  -- Who asked. Stored so a request cannot be replayed by someone else.
  requested_by   uuid REFERENCES users(id) ON DELETE SET NULL,
  reason         text,
  status         text NOT NULL DEFAULT 'pending'
                 CHECK (status IN ('pending', 'completed', 'refused')),
  -- 'anonymised' (in place) or 'deleted' (a record with no dependants, e.g. a
  -- member added by mistake). Both are honest; the column says which happened.
  method         text CHECK (method IN ('anonymised', 'deleted')),
  completed_at   timestamptz,
  completed_by   uuid REFERENCES users(id) ON DELETE SET NULL,
  -- Fields that were cleared, so support can answer "what did you remove?".
  cleared_fields jsonb NOT NULL DEFAULT '[]'::jsonb,
  org_unit_id    uuid REFERENCES org_units(id) ON DELETE SET NULL,
  created_at     timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS erasure_requests_entity_idx
  ON erasure_requests (entity, entity_id, created_at DESC);
CREATE INDEX IF NOT EXISTS erasure_requests_status_idx ON erasure_requests (status);

-- A person may be erased once; the unique partial index makes a double-tap a
-- no-op instead of two rows with two different stories.
CREATE UNIQUE INDEX IF NOT EXISTS erasure_requests_one_completed_idx
  ON erasure_requests (entity, entity_id)
  WHERE status = 'completed';

-- ---------------------------------------------------------------- retention
-- Per-table retention in days. Rows older than the window are candidates for
-- the retention job; nothing here deletes automatically (see docs/COMPLIANCE.md:
-- a human confirms the monthly run).
CREATE TABLE IF NOT EXISTS retention_policy (
  table_name   text PRIMARY KEY,
  retain_days  integer NOT NULL CHECK (retain_days > 0),
  -- 'active' rows are never touched by retention; e.g. converts stay for as long
  -- as the person is being followed up.
  only_inactive boolean NOT NULL DEFAULT true,
  rationale    text NOT NULL,
  updated_at   timestamptz NOT NULL DEFAULT now()
);

-- ---------------------------------------------------------------- RLS
ALTER TABLE consent_events     ENABLE ROW LEVEL SECURITY;
ALTER TABLE erasure_requests   ENABLE ROW LEVEL SECURITY;
ALTER TABLE retention_policy   ENABLE ROW LEVEL SECURITY;
ALTER TABLE consent_events     FORCE ROW LEVEL SECURITY;
ALTER TABLE erasure_requests   FORCE ROW LEVEL SECURITY;
ALTER TABLE retention_policy   FORCE ROW LEVEL SECURITY;

-- Consent history follows the record it belongs to: if you may read the convert,
-- you may read its consent trail.
DROP POLICY IF EXISTS consent_events_select ON consent_events;
CREATE POLICY consent_events_select ON consent_events FOR SELECT
  USING (
    app_is_admin()
    OR (entity = 'converts' AND EXISTS (
          SELECT 1 FROM converts c
           WHERE c.id = consent_events.entity_id
             AND app_can_access_unit(c.owner_org_unit_id)))
    OR (entity = 'members' AND EXISTS (
          SELECT 1 FROM members m
           WHERE m.id = consent_events.entity_id
             AND app_can_access_unit(m.org_unit_id)))
  );

DROP POLICY IF EXISTS consent_events_insert ON consent_events;
CREATE POLICY consent_events_insert ON consent_events FOR INSERT
  WITH CHECK (app_is_authenticated());

-- Erasure rows are scoped to the unit that filed them.
DROP POLICY IF EXISTS erasure_requests_select ON erasure_requests;
CREATE POLICY erasure_requests_select ON erasure_requests FOR SELECT
  USING (app_is_admin() OR org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id));

DROP POLICY IF EXISTS erasure_requests_write ON erasure_requests;
CREATE POLICY erasure_requests_write ON erasure_requests FOR ALL
  USING (app_is_admin() OR org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id))
  WITH CHECK (app_is_admin() OR org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id));

-- The policy table is church-wide configuration: read by everyone (the app shows
-- "we keep this for N days"), written only by Admin.
DROP POLICY IF EXISTS retention_policy_select ON retention_policy;
CREATE POLICY retention_policy_select ON retention_policy FOR SELECT
  USING (app_is_authenticated());

DROP POLICY IF EXISTS retention_policy_write ON retention_policy;
CREATE POLICY retention_policy_write ON retention_policy FOR ALL
  USING (app_is_admin())
  WITH CHECK (app_is_admin());

GRANT SELECT, INSERT ON consent_events TO goye_app;
GRANT SELECT, INSERT, UPDATE ON erasure_requests TO goye_app;
GRANT SELECT, INSERT, UPDATE ON retention_policy TO goye_app;

INSERT INTO retention_policy (table_name, retain_days, only_inactive, rationale) VALUES
  ('converts',        2555, true,  'An active convert is never aged out; a closed/removed record is kept 7 years for church statistical history, then anonymised.'),
  ('members',         2555, true,  'Member register is a church record; inactive members stay 7 years after leaving, then anonymised.'),
  ('followup_logs',    730, true,  'Follow-up notes: 2 years, enough for one annual review cycle.'),
  ('tract_views',      365, true,  'Aggregate analytics only; raw views stop being useful after a year.'),
  ('otp_codes',          1, false, 'Login codes are worthless after a day; kept 24h for support.'),
  ('refresh_tokens',    30, true,  'Expired refresh tokens are purged 30 days after expiry (security forensics window).'),
  ('audit_logs',      2555, false, 'Audit trail of who saw or changed personal data: 7 years.'),
  ('sync_conflicts',   730, true,  'Conflict records are diagnostic; 2 years.'),
  ('message_usage',    730, true,  'Counters only, no personal data: 2 years for budget comparisons year on year.')
ON CONFLICT (table_name) DO NOTHING;

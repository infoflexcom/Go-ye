-- 007_phase3.sql
-- Core-module support (Phase 3): follow-up escalation chain, tract CMS columns
-- and open-tracking, and the small amount of bookkeeping the dashboards need.
--
-- Nothing here changes an existing column's meaning, so the Phase 2 suites keep
-- passing unchanged.

-- ---------------------------------------------------------------- tracts
ALTER TABLE tracts ADD COLUMN IF NOT EXISTS kind text NOT NULL DEFAULT 'text'
  CHECK (kind IN ('text', 'slides', 'video'));
ALTER TABLE tracts ADD COLUMN IF NOT EXISTS body text;
ALTER TABLE tracts ADD COLUMN IF NOT EXISTS media_url text;
ALTER TABLE tracts ADD COLUMN IF NOT EXISTS thumbnail_url text;
ALTER TABLE tracts ADD COLUMN IF NOT EXISTS is_published boolean NOT NULL DEFAULT false;
ALTER TABLE tracts ADD COLUMN IF NOT EXISTS created_by_user_id uuid REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE tracts ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();
CREATE INDEX IF NOT EXISTS tracts_language_idx ON tracts (language, is_published);

-- One row per link opened. Kept separate from tract_shares (one row per share)
-- so analytics can answer "shares" and "opens" independently.
CREATE TABLE IF NOT EXISTS tract_views (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  share_id      uuid NOT NULL REFERENCES tract_shares(id) ON DELETE CASCADE,
  tract_id      uuid NOT NULL REFERENCES tracts(id) ON DELETE CASCADE,
  viewer_ip_hash text,
  user_agent    text,
  opened_at     timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS tract_views_share_idx ON tract_views (share_id);
CREATE INDEX IF NOT EXISTS tract_views_tract_idx ON tract_views (tract_id, opened_at DESC);

-- The share token is what a trackable link carries; it must be unique and
-- unguessable, and it is not the primary key so links survive a re-issue.
ALTER TABLE tract_shares ADD COLUMN IF NOT EXISTS share_token text;
ALTER TABLE tract_shares ADD COLUMN IF NOT EXISTS opens integer NOT NULL DEFAULT 0;
CREATE UNIQUE INDEX IF NOT EXISTS tract_shares_token_idx ON tract_shares (share_token)
  WHERE share_token IS NOT NULL;

-- ---------------------------------------------------------------- follow-up
-- Escalation needs to know who responsibility moved to and when, and the
-- simulation tests need a deterministic clock per task.
ALTER TABLE followup_tasks ADD COLUMN IF NOT EXISTS escalated_to_user_id uuid
  REFERENCES users(id) ON DELETE SET NULL;
ALTER TABLE followup_tasks ADD COLUMN IF NOT EXISTS escalated_at timestamptz;
ALTER TABLE followup_tasks ADD COLUMN IF NOT EXISTS escalation_level integer NOT NULL DEFAULT 0;
CREATE INDEX IF NOT EXISTS followup_tasks_open_idx
  ON followup_tasks (assigned_user_id, status, due_at);

-- A task is owned by the unit that created it, so the Phase 2 RLS policy can
-- scope it without joining through converts.
ALTER TABLE followup_tasks ADD COLUMN IF NOT EXISTS org_unit_id uuid
  REFERENCES org_units(id) ON DELETE RESTRICT;

-- Backfill from the convert's owner so existing rows stay visible.
UPDATE followup_tasks t
   SET org_unit_id = c.owner_org_unit_id
  FROM converts c
 WHERE t.convert_id = c.id AND t.org_unit_id IS NULL;

-- A task belongs to the unit that owns the convert: writes and reads follow the
-- same subtree rule as everything else. Tracts are a global library (readable by
-- all, writable by Admin) and tract_shares stay unit-scoped (Phase 2 policy).
ALTER TABLE followup_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE followup_tasks FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS followup_tasks_select ON followup_tasks;
CREATE POLICY followup_tasks_select ON followup_tasks FOR SELECT
  USING (org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id));

DROP POLICY IF EXISTS followup_tasks_insert ON followup_tasks;
CREATE POLICY followup_tasks_insert ON followup_tasks FOR INSERT
  WITH CHECK (org_unit_id IS NOT NULL AND app_owns_unit(org_unit_id));

DROP POLICY IF EXISTS followup_tasks_update ON followup_tasks;
CREATE POLICY followup_tasks_update ON followup_tasks FOR UPDATE
  USING (org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id))
  WITH CHECK (org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id));

ALTER TABLE tract_views ENABLE ROW LEVEL SECURITY;
ALTER TABLE tract_views FORCE ROW LEVEL SECURITY;
-- tract_shares has its own RLS policy, so this subquery runs as the caller:
-- a leader sees opens for shares made in their subtree and never for a sibling's.
DROP POLICY IF EXISTS tract_views_select ON tract_views;
CREATE POLICY tract_views_select ON tract_views FOR SELECT
  USING (app_is_admin() OR share_id IN (SELECT id FROM tract_shares));

GRANT SELECT, INSERT, UPDATE ON tracts, tract_shares, tract_views TO goye_app;

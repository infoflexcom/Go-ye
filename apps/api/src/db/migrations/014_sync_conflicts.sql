-- 014_sync_conflicts.sql
-- Offline-first hardening (Phase 4.2).
--
-- The rule the Master Spec asks for: edits are last-write-wins, but never SILENT.
-- Every write that overwrites a newer server row must leave a conflict row that
-- names the fields, because "a member's phone number changed twice offline" is
-- exactly the kind of thing a parish clerk has to be able to explain later.
--
-- Versioning is a monotonic integer bumped by trigger, not `updated_at`: two
-- writes inside the same clock tick (an offline replay can land two in one
-- millisecond) would compare equal on a timestamp and let an older edit win.

ALTER TABLE converts ADD COLUMN IF NOT EXISTS version integer NOT NULL DEFAULT 1;
ALTER TABLE members  ADD COLUMN IF NOT EXISTS version integer NOT NULL DEFAULT 1;

CREATE OR REPLACE FUNCTION bump_version() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  NEW.version := OLD.version + 1;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS converts_bump_version_trg ON converts;
CREATE TRIGGER converts_bump_version_trg
  BEFORE UPDATE ON converts
  FOR EACH ROW EXECUTE FUNCTION bump_version();

DROP TRIGGER IF EXISTS members_bump_version_trg ON members;
CREATE TRIGGER members_bump_version_trg
  BEFORE UPDATE ON members
  FOR EACH ROW EXECUTE FUNCTION bump_version();

-- Makes "give me this row at version N" cheap; the version itself comes from the
-- DEFAULT above (a new row is version 1) and the trigger on every later UPDATE.
CREATE INDEX IF NOT EXISTS converts_version_idx ON converts (id, version);
CREATE INDEX IF NOT EXISTS members_version_idx ON members (id, version);

CREATE TABLE IF NOT EXISTS sync_conflicts (
  id             uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  entity         text NOT NULL CHECK (entity IN ('converts', 'members')),
  entity_id      uuid NOT NULL,
  -- Token the device held when it made the edit. NULL means "client did not say".
  client_version integer,
  -- Version that won (the one now stored).
  server_version integer NOT NULL,
  -- Which fields differed: {"phone": {"device": "...", "server": "..."}}.
  fields         jsonb NOT NULL DEFAULT '{}'::jsonb,
  actor_user_id  uuid REFERENCES users(id) ON DELETE SET NULL,
  client_uuid    uuid,
  org_unit_id    uuid REFERENCES org_units(id) ON DELETE SET NULL,
  created_at     timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS sync_conflicts_entity_idx
  ON sync_conflicts (entity, entity_id, created_at DESC);
CREATE INDEX IF NOT EXISTS sync_conflicts_unit_idx
  ON sync_conflicts (org_unit_id, created_at DESC);

-- Conflicts are ordinary tenant data: a leader sees the conflicts of their own
-- subtree, an Admin sees everything. Inserts come from the API running as the
-- user, so `app_user_id()` is set when a row is written.
ALTER TABLE sync_conflicts ENABLE ROW LEVEL SECURITY;
ALTER TABLE sync_conflicts FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS sync_conflicts_select ON sync_conflicts;
CREATE POLICY sync_conflicts_select ON sync_conflicts FOR SELECT
  USING (app_is_admin() OR org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id));

DROP POLICY IF EXISTS sync_conflicts_insert ON sync_conflicts;
CREATE POLICY sync_conflicts_insert ON sync_conflicts FOR INSERT
  WITH CHECK (app_is_authenticated());

GRANT SELECT, INSERT ON sync_conflicts TO goye_app;

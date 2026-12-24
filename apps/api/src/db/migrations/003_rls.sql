-- 003_rls.sql
-- Row-Level Security: a user sees rows whose unit path equals or descends from
-- their own unit path. Never siblings, never parents. Admin sees everything.
--
-- The per-request context is set by the API with:
--     SET LOCAL app.user_id = '<uuid>';
-- which is transaction-scoped, so a pooled connection cannot leak it to the
-- next request.

-- ---------------------------------------------------------------- roles
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'goye_app') THEN
    CREATE ROLE goye_app NOLOGIN;
  END IF;
END $$;

GRANT USAGE ON SCHEMA public TO goye_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO goye_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO goye_app;

-- ---------------------------------------------------------------- context helpers
-- SECURITY DEFINER so reading the caller's own identity is never blocked by RLS
-- (otherwise the policy that reads `users` would recurse through `users`).

CREATE OR REPLACE FUNCTION app_user_id() RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT NULLIF(current_setting('app.user_id', true), '')::uuid;
$$;

CREATE OR REPLACE FUNCTION app_user_role() RETURNS user_role
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT role FROM users WHERE id = app_user_id() AND is_active;
$$;

CREATE OR REPLACE FUNCTION app_user_unit_id() RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT org_unit_id FROM users WHERE id = app_user_id() AND is_active;
$$;

-- The ltree path of the caller's unit. NULL for Admin (no unit) or anonymous.
CREATE OR REPLACE FUNCTION app_user_path() RETURNS ltree
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT ou.path
    FROM users u
    JOIN org_units ou ON ou.id = u.org_unit_id
   WHERE u.id = app_user_id() AND u.is_active;
$$;

CREATE OR REPLACE FUNCTION app_is_admin() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT COALESCE(
    (SELECT role = 'ADMIN' FROM users WHERE id = app_user_id() AND is_active),
    false);
$$;

-- Can the caller see/touch rows owned by this org unit?
CREATE OR REPLACE FUNCTION app_can_access_unit(p_unit_id uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT app_is_admin()
      OR EXISTS (
        SELECT 1 FROM org_units
         WHERE id = p_unit_id
           AND path <@ app_user_path()
      );
$$;

-- Is this unit exactly the caller's own unit? (used for writes)
CREATE OR REPLACE FUNCTION app_owns_unit(p_unit_id uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT app_is_admin() OR p_unit_id = app_user_unit_id();
$$;

GRANT EXECUTE ON FUNCTION app_user_id(), app_user_role(), app_user_unit_id(),
  app_user_path(), app_is_admin(), app_can_access_unit(uuid), app_owns_unit(uuid)
  TO goye_app;

-- ---------------------------------------------------------------- enable RLS
ALTER TABLE converts       ENABLE ROW LEVEL SECURITY;
ALTER TABLE members        ENABLE ROW LEVEL SECURITY;
ALTER TABLE followup_tasks ENABLE ROW LEVEL SECURITY;
ALTER TABLE followup_logs  ENABLE ROW LEVEL SECURITY;
ALTER TABLE tract_shares   ENABLE ROW LEVEL SECURITY;
ALTER TABLE unit_stats     ENABLE ROW LEVEL SECURITY;
ALTER TABLE users          ENABLE ROW LEVEL SECURITY;
ALTER TABLE org_units      ENABLE ROW LEVEL SECURITY;
ALTER TABLE stage_history  ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs     ENABLE ROW LEVEL SECURITY;

-- Also apply to the table owner (postgres in tests, the app role in production),
-- otherwise the owner silently bypasses every policy.
ALTER TABLE converts       FORCE ROW LEVEL SECURITY;
ALTER TABLE members        FORCE ROW LEVEL SECURITY;
ALTER TABLE followup_tasks FORCE ROW LEVEL SECURITY;
ALTER TABLE followup_logs  FORCE ROW LEVEL SECURITY;
ALTER TABLE tract_shares   FORCE ROW LEVEL SECURITY;
ALTER TABLE unit_stats     FORCE ROW LEVEL SECURITY;
ALTER TABLE users          FORCE ROW LEVEL SECURITY;
ALTER TABLE org_units      FORCE ROW LEVEL SECURITY;
ALTER TABLE stage_history  FORCE ROW LEVEL SECURITY;
ALTER TABLE audit_logs     FORCE ROW LEVEL SECURITY;

-- ---------------------------------------------------------------- converts
DROP POLICY IF EXISTS converts_select ON converts;
CREATE POLICY converts_select ON converts FOR SELECT
  USING (app_can_access_unit(owner_org_unit_id));

DROP POLICY IF EXISTS converts_insert ON converts;
CREATE POLICY converts_insert ON converts FOR INSERT
  -- every level may register converts in its OWN unit only, never outside its subtree
  WITH CHECK (app_owns_unit(owner_org_unit_id));

DROP POLICY IF EXISTS converts_update ON converts;
CREATE POLICY converts_update ON converts FOR UPDATE
  USING (app_owns_unit(owner_org_unit_id))
  WITH CHECK (app_owns_unit(owner_org_unit_id));

DROP POLICY IF EXISTS converts_delete ON converts;
CREATE POLICY converts_delete ON converts FOR DELETE
  USING (app_owns_unit(owner_org_unit_id));

-- ---------------------------------------------------------------- members
DROP POLICY IF EXISTS members_select ON members;
CREATE POLICY members_select ON members FOR SELECT
  USING (app_can_access_unit(org_unit_id));

DROP POLICY IF EXISTS members_insert ON members;
CREATE POLICY members_insert ON members FOR INSERT
  WITH CHECK (app_owns_unit(org_unit_id));

DROP POLICY IF EXISTS members_update ON members;
CREATE POLICY members_update ON members FOR UPDATE
  USING (app_owns_unit(org_unit_id))
  WITH CHECK (app_owns_unit(org_unit_id));

DROP POLICY IF EXISTS members_delete ON members;
CREATE POLICY members_delete ON members FOR DELETE
  USING (app_owns_unit(org_unit_id));

-- ---------------------------------------------------------------- follow-up
DROP POLICY IF EXISTS followup_tasks_select ON followup_tasks;
CREATE POLICY followup_tasks_select ON followup_tasks FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_tasks.convert_id
       AND app_can_access_unit(c.owner_org_unit_id)));

DROP POLICY IF EXISTS followup_tasks_write ON followup_tasks;
CREATE POLICY followup_tasks_write ON followup_tasks FOR ALL
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_tasks.convert_id
       AND app_owns_unit(c.owner_org_unit_id)))
  WITH CHECK (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_tasks.convert_id
       AND app_owns_unit(c.owner_org_unit_id)));

DROP POLICY IF EXISTS followup_logs_select ON followup_logs;
CREATE POLICY followup_logs_select ON followup_logs FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_logs.convert_id
       AND app_can_access_unit(c.owner_org_unit_id)));

DROP POLICY IF EXISTS followup_logs_write ON followup_logs;
CREATE POLICY followup_logs_write ON followup_logs FOR ALL
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_logs.convert_id
       AND app_can_access_unit(c.owner_org_unit_id)))
  WITH CHECK (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_logs.convert_id
       AND app_can_access_unit(c.owner_org_unit_id)));

-- ---------------------------------------------------------------- tract_shares
DROP POLICY IF EXISTS tract_shares_select ON tract_shares;
CREATE POLICY tract_shares_select ON tract_shares FOR SELECT
  USING (app_can_access_unit(org_unit_id));

DROP POLICY IF EXISTS tract_shares_insert ON tract_shares;
CREATE POLICY tract_shares_insert ON tract_shares FOR INSERT
  WITH CHECK (app_owns_unit(org_unit_id));

-- ---------------------------------------------------------------- unit_stats
DROP POLICY IF EXISTS unit_stats_select ON unit_stats;
CREATE POLICY unit_stats_select ON unit_stats FOR SELECT
  USING (app_can_access_unit(unit_id));

DROP POLICY IF EXISTS unit_stats_write ON unit_stats;
CREATE POLICY unit_stats_write ON unit_stats FOR ALL
  USING (app_owns_unit(unit_id))
  WITH CHECK (app_owns_unit(unit_id));

-- ---------------------------------------------------------------- org_units / users / history / audit
DROP POLICY IF EXISTS org_units_select ON org_units;
CREATE POLICY org_units_select ON org_units FOR SELECT
  USING (app_is_admin() OR path <@ app_user_path());

DROP POLICY IF EXISTS org_units_write ON org_units;
CREATE POLICY org_units_write ON org_units FOR ALL
  USING (app_is_admin())
  WITH CHECK (app_is_admin());

DROP POLICY IF EXISTS users_select ON users;
CREATE POLICY users_select ON users FOR SELECT
  USING (app_is_admin() OR org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id));

DROP POLICY IF EXISTS users_write ON users;
CREATE POLICY users_write ON users FOR ALL
  USING (app_is_admin())
  WITH CHECK (app_is_admin());

DROP POLICY IF EXISTS stage_history_select ON stage_history;
CREATE POLICY stage_history_select ON stage_history FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = stage_history.convert_id
       AND app_can_access_unit(c.owner_org_unit_id)));

DROP POLICY IF EXISTS stage_history_insert ON stage_history;
CREATE POLICY stage_history_insert ON stage_history FOR INSERT
  WITH CHECK (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = stage_history.convert_id
       AND app_owns_unit(c.owner_org_unit_id)));

DROP POLICY IF EXISTS audit_logs_select ON audit_logs;
CREATE POLICY audit_logs_select ON audit_logs FOR SELECT
  USING (app_is_admin());

DROP POLICY IF EXISTS audit_logs_insert ON audit_logs;
CREATE POLICY audit_logs_insert ON audit_logs FOR INSERT
  WITH CHECK (true);

-- ---------------------------------------------------------------- stage history writer
CREATE OR REPLACE FUNCTION converts_stage_history() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.stage IS DISTINCT FROM OLD.stage THEN
    INSERT INTO stage_history (convert_id, from_stage, to_stage, changed_by_user_id)
    VALUES (NEW.id, OLD.stage, NEW.stage, app_user_id());
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS converts_stage_history_trg ON converts;
CREATE TRIGGER converts_stage_history_trg
  AFTER UPDATE OF stage ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_stage_history();

CREATE OR REPLACE FUNCTION converts_touch() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at := now(); RETURN NEW; END $$;

DROP TRIGGER IF EXISTS converts_touch_trg ON converts;
CREATE TRIGGER converts_touch_trg
  BEFORE UPDATE ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_touch();

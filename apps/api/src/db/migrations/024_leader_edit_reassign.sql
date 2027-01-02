-- 024: leaders edit and reassign converts in their own subtree.
--
-- Until now only the OWNING unit could UPDATE a convert (converts_update =
-- app_owns_unit). The rule the owner set is different: each level's admin
-- (parish pastor, area, zone, province, region, country leader, and Admin) may
-- edit and reassign any convert whose unit is their own or below. Never a
-- sibling, never a parent.
--
-- Soul winners and follow-up workers keep what they had: their own unit's
-- converts, but no reassignment.
--
-- Enforced here (RLS and triggers) as well as in the API.

-- ---------------------------------------------------------------- who is a leader
-- Every role except the two field roles leads something. A leader's reach is the
-- subtree of their unit (app_can_access_unit) plus any unit they lead
-- (app_is_in_led_subtree). Admin is covered by app_owns_unit.
CREATE OR REPLACE FUNCTION app_is_leader_role() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT COALESCE(app_user_role()::text NOT IN ('SOUL_WINNER', 'FOLLOWUP_WORKER'), false);
$$;

-- Edit rule for a convert owned by p_unit.
CREATE OR REPLACE FUNCTION app_can_edit_convert(p_unit uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT app_owns_unit(p_unit)
      OR (app_is_leader_role()
          AND (app_can_access_unit(p_unit) OR app_is_in_led_subtree(p_unit)));
$$;

GRANT EXECUTE ON FUNCTION app_is_leader_role(), app_can_edit_convert(uuid) TO goye_app;

DROP POLICY IF EXISTS converts_update ON converts;
CREATE POLICY converts_update ON converts FOR UPDATE
  USING (app_can_edit_convert(owner_org_unit_id))
  WITH CHECK (app_can_edit_convert(owner_org_unit_id));

-- ---------------------------------------------------------------- parish reassignment scope
-- Moving a decision to another parish is a leader's act and the target parish
-- must lie inside the leader's own subtree. The follow-up worker is already
-- checked by converts_assignee_scope (migration 023).
CREATE OR REPLACE FUNCTION converts_parish_reassign_scope() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
DECLARE
  target_path ltree;
BEGIN
  IF NEW.assigned_parish_id IS NOT DISTINCT FROM OLD.assigned_parish_id THEN
    RETURN NEW;
  END IF;
  IF app_is_admin() THEN
    RETURN NEW;
  END IF;
  IF NOT app_is_leader_role() THEN
    RAISE EXCEPTION 'Only a leader may reassign a decision to another parish.'
      USING ERRCODE = '42501';
  END IF;
  IF NEW.assigned_parish_id IS NULL THEN
    RETURN NEW;
  END IF;
  SELECT path INTO target_path FROM org_units
   WHERE id = NEW.assigned_parish_id AND level = 'parish';
  IF target_path IS NULL
     OR NOT (target_path <@ app_user_path()
             OR app_is_in_led_subtree(NEW.assigned_parish_id)) THEN
    RAISE EXCEPTION 'That parish is outside your scope, so the decision cannot be reassigned to it.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS converts_parish_reassign_scope_trg ON converts;
CREATE TRIGGER converts_parish_reassign_scope_trg
  BEFORE UPDATE OF assigned_parish_id ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_parish_reassign_scope();

-- ---------------------------------------------------------------- audit log
-- One row per edit or reassignment: who, when, and the before and after values
-- of the fields that changed. Append-only: no UPDATE or DELETE policy exists.
CREATE TABLE IF NOT EXISTS convert_audit (
  id              bigserial PRIMARY KEY,
  convert_id      uuid NOT NULL REFERENCES converts(id) ON DELETE CASCADE,
  actor_user_id   uuid REFERENCES users(id),
  action          text NOT NULL CHECK (action IN ('edit', 'reassign')),
  before_values   jsonb NOT NULL,
  after_values    jsonb NOT NULL,
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS convert_audit_convert_idx ON convert_audit (convert_id, created_at);

ALTER TABLE convert_audit ENABLE ROW LEVEL SECURITY;
ALTER TABLE convert_audit FORCE ROW LEVEL SECURITY;

-- The owner unit of a convert, read without RLS, for the audit read rule only.
CREATE OR REPLACE FUNCTION app_convert_owner_unit(p_convert uuid) RETURNS uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT owner_org_unit_id FROM converts WHERE id = p_convert;
$$;

GRANT EXECUTE ON FUNCTION app_convert_owner_unit(uuid) TO goye_app;

DROP POLICY IF EXISTS convert_audit_select ON convert_audit;
CREATE POLICY convert_audit_select ON convert_audit FOR SELECT
  USING (
    app_is_admin()
    OR actor_user_id = app_user_id()
    OR app_can_access_unit(app_convert_owner_unit(convert_id))
  );

DROP POLICY IF EXISTS convert_audit_insert ON convert_audit;
CREATE POLICY convert_audit_insert ON convert_audit FOR INSERT
  WITH CHECK (actor_user_id IS NOT DISTINCT FROM app_user_id());

GRANT SELECT, INSERT ON convert_audit TO goye_app;
GRANT USAGE, SELECT ON SEQUENCE convert_audit_id_seq TO goye_app;

CREATE OR REPLACE FUNCTION converts_audit_edit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
DECLARE
  before_v jsonb := '{}'::jsonb;
  after_v  jsonb := '{}'::jsonb;
  act      text;
BEGIN
  IF NEW.full_name IS DISTINCT FROM OLD.full_name THEN
    before_v := before_v || jsonb_build_object('full_name', OLD.full_name);
    after_v  := after_v  || jsonb_build_object('full_name', NEW.full_name);
  END IF;
  IF NEW.phone IS DISTINCT FROM OLD.phone THEN
    before_v := before_v || jsonb_build_object('phone', OLD.phone);
    after_v  := after_v  || jsonb_build_object('phone', NEW.phone);
  END IF;
  IF NEW.address IS DISTINCT FROM OLD.address THEN
    before_v := before_v || jsonb_build_object('address', OLD.address);
    after_v  := after_v  || jsonb_build_object('address', NEW.address);
  END IF;
  IF NEW.language IS DISTINCT FROM OLD.language THEN
    before_v := before_v || jsonb_build_object('language', OLD.language);
    after_v  := after_v  || jsonb_build_object('language', NEW.language);
  END IF;
  IF NEW.notes IS DISTINCT FROM OLD.notes THEN
    before_v := before_v || jsonb_build_object('notes', OLD.notes);
    after_v  := after_v  || jsonb_build_object('notes', NEW.notes);
  END IF;
  IF NEW.stage IS DISTINCT FROM OLD.stage THEN
    before_v := before_v || jsonb_build_object('stage', OLD.stage);
    after_v  := after_v  || jsonb_build_object('stage', NEW.stage);
  END IF;
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    before_v := before_v || jsonb_build_object('status', OLD.status);
    after_v  := after_v  || jsonb_build_object('status', NEW.status);
  END IF;
  IF NEW.assigned_parish_id IS DISTINCT FROM OLD.assigned_parish_id THEN
    before_v := before_v || jsonb_build_object('assigned_parish_id', OLD.assigned_parish_id);
    after_v  := after_v  || jsonb_build_object('assigned_parish_id', NEW.assigned_parish_id);
  END IF;
  IF NEW.assigned_followup_user_id IS DISTINCT FROM OLD.assigned_followup_user_id THEN
    before_v := before_v || jsonb_build_object('assigned_followup_user_id', OLD.assigned_followup_user_id);
    after_v  := after_v  || jsonb_build_object('assigned_followup_user_id', NEW.assigned_followup_user_id);
  END IF;

  IF before_v = '{}'::jsonb THEN
    RETURN NEW;
  END IF;

  act := CASE
    WHEN NEW.assigned_parish_id IS DISTINCT FROM OLD.assigned_parish_id
      OR NEW.assigned_followup_user_id IS DISTINCT FROM OLD.assigned_followup_user_id
    THEN 'reassign' ELSE 'edit' END;

  INSERT INTO convert_audit (convert_id, actor_user_id, action, before_values, after_values)
  VALUES (NEW.id, app_user_id(), act, before_v, after_v);
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS converts_audit_edit_trg ON converts;
CREATE TRIGGER converts_audit_edit_trg
  AFTER UPDATE ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_audit_edit();

-- 023_followup_assignment.sql
-- A leader assigns a person beneath them to follow up a New Decision, and that
-- person sees the decision and its reminders when they sign in.
--
-- Until now a convert and its follow-up tasks were visible only to the unit that
-- owns the convert and the units above it. An assignee in a different branch
-- could not open the decision they had been given, so the assignment was a name
-- on a screen they could not reach.
--
-- The rules, all enforced here (the API checks the same thing first for a clear
-- message; this is the backstop):
--
--  * Who may be assigned: an active person whose unit sits inside the caller's
--    own subtree. Admin may assign anyone.
--  * An assignee may READ the decision and its reminders, and may complete their
--    own reminders and log contact on that decision.
--  * An assignee may NOT edit the decision itself, reassign it, or see anything
--    else outside their own unit's subtree.
--  * Reassigning a decision moves its pending reminders to the new person.

-- ---------------------------------------------------------------- who can be assigned
CREATE OR REPLACE FUNCTION app_can_assign_followup(p_user uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT app_is_admin()
      OR EXISTS (
           SELECT 1
             FROM users u
             JOIN org_units ou ON ou.id = u.org_unit_id
            WHERE u.id = p_user
              AND u.is_active
              AND app_user_path() IS NOT NULL
              AND ou.path <@ app_user_path());
$$;

GRANT EXECUTE ON FUNCTION app_can_assign_followup(uuid) TO goye_app;

-- ---------------------------------------------------------------- converts: who may read
-- The assignee reads the decision even though it is owned by another branch.
DROP POLICY IF EXISTS converts_select ON converts;
CREATE POLICY converts_select ON converts FOR SELECT
  USING (
    app_can_access_unit(owner_org_unit_id)
    OR assigned_followup_user_id = app_user_id()
  );

-- ---------------------------------------------------------------- converts: assignment checks
CREATE OR REPLACE FUNCTION converts_assignee_scope() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF NEW.assigned_followup_user_id IS NOT NULL
     AND (TG_OP = 'INSERT'
          OR NEW.assigned_followup_user_id IS DISTINCT FROM OLD.assigned_followup_user_id)
     AND NOT app_can_assign_followup(NEW.assigned_followup_user_id) THEN
    RAISE EXCEPTION 'That person is outside your scope, so they cannot follow up this decision.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS converts_assignee_scope_trg ON converts;
CREATE TRIGGER converts_assignee_scope_trg
  BEFORE INSERT OR UPDATE OF assigned_followup_user_id ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_assignee_scope();

-- ---------------------------------------------------------------- reassign pending reminders
-- Only pending reminders move. Done ones keep the person who did them.
CREATE OR REPLACE FUNCTION converts_followup_reassign() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF NEW.assigned_followup_user_id IS NOT NULL
     AND NEW.assigned_followup_user_id IS DISTINCT FROM OLD.assigned_followup_user_id THEN
    UPDATE followup_tasks
       SET assigned_user_id = NEW.assigned_followup_user_id
     WHERE convert_id = NEW.id
       AND status = 'pending'
       AND assigned_user_id IS DISTINCT FROM NEW.assigned_followup_user_id;
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS converts_followup_reassign_trg ON converts;
CREATE TRIGGER converts_followup_reassign_trg
  AFTER UPDATE OF assigned_followup_user_id ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_followup_reassign();

-- ---------------------------------------------------------------- reminders
-- Read: the owning unit (as before) or the person the reminder is assigned to.
DROP POLICY IF EXISTS followup_tasks_select ON followup_tasks;
CREATE POLICY followup_tasks_select ON followup_tasks FOR SELECT
  USING (
    (org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id))
    OR assigned_user_id = app_user_id()
  );

-- Update (completing a reminder): the owning unit, or the assignee. The check
-- keeps an assignee on their own reminders, so they cannot hand one away.
DROP POLICY IF EXISTS followup_tasks_update ON followup_tasks;
CREATE POLICY followup_tasks_update ON followup_tasks FOR UPDATE
  USING (
    (org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id))
    OR assigned_user_id = app_user_id()
  )
  WITH CHECK (
    (org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id))
    OR assigned_user_id = app_user_id()
  );

-- ---------------------------------------------------------------- contact log
-- Logging contact on a decision: the owning unit, or the assignee of that decision.
DROP POLICY IF EXISTS followup_logs_select ON followup_logs;
CREATE POLICY followup_logs_select ON followup_logs FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_logs.convert_id
       AND (app_can_access_unit(c.owner_org_unit_id)
            OR c.assigned_followup_user_id = app_user_id())));

DROP POLICY IF EXISTS followup_logs_write ON followup_logs;
CREATE POLICY followup_logs_write ON followup_logs FOR ALL
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_logs.convert_id
       AND (app_can_access_unit(c.owner_org_unit_id)
            OR c.assigned_followup_user_id = app_user_id())))
  WITH CHECK (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_logs.convert_id
       AND (app_can_access_unit(c.owner_org_unit_id)
            OR c.assigned_followup_user_id = app_user_id())));

-- ---------------------------------------------------------------- assign (leader, any level below)
-- A leader may assign a follow-up person to a decision anywhere in their subtree,
-- even though they may not edit that decision. Only the assignee column changes:
-- the function is the single, narrow write path for it, so leaders get the one
-- capability without gaining edit rights over other units' decisions.
CREATE OR REPLACE FUNCTION assign_convert_followup(p_convert uuid, p_user uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = p_convert
       AND app_can_access_unit(c.owner_org_unit_id)
  ) THEN
    RAISE EXCEPTION 'This unit is outside your scope.' USING ERRCODE = '42501';
  END IF;

  IF NOT app_can_assign_followup(p_user) THEN
    RAISE EXCEPTION 'That person is outside your scope, so they cannot follow up this decision.'
      USING ERRCODE = '42501';
  END IF;

  UPDATE converts SET assigned_followup_user_id = p_user WHERE id = p_convert;
END $$;

GRANT EXECUTE ON FUNCTION assign_convert_followup(uuid, uuid) TO goye_app;

-- ---------------------------------------------------------------- the owning unit's name
-- Reading a decision joins its owning unit for the name shown on screen. An
-- assignee in another branch cannot see that unit under org_units RLS, so the
-- join dropped the row and a decision assigned to them read as "not found".
-- Widening org_units_select would hand the assignee the whole row, including the
-- ancestor ids inside its ltree path. Instead, a definer function returns only
-- the NAME, and only when the caller could see that unit anyway, or when a
-- decision owned by it is assigned to the caller.
CREATE OR REPLACE FUNCTION app_is_owner_of_assigned_convert(p_unit uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT EXISTS (
    SELECT 1 FROM converts c
     WHERE c.owner_org_unit_id = p_unit
       AND c.assigned_followup_user_id = app_user_id());
$$;

CREATE OR REPLACE FUNCTION app_owner_unit_name(p_unit uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT o.name
    FROM org_units o
   WHERE o.id = p_unit
     AND (app_is_admin()
          OR o.path <@ app_user_path()
          OR app_is_in_led_subtree(o.id)
          OR app_is_owner_of_assigned_convert(o.id));
$$;

GRANT EXECUTE ON FUNCTION app_is_owner_of_assigned_convert(uuid) TO goye_app;
GRANT EXECUTE ON FUNCTION app_owner_unit_name(uuid) TO goye_app;

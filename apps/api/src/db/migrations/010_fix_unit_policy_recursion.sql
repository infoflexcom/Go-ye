-- 010_fix_unit_policy_recursion.sql
-- 008/009 put a subquery on `org_units` inside an `org_units` policy. Postgres
-- applies the row policy to that subquery too, so evaluating a CREATE recursed
-- into itself: `42P17 infinite recursion detected in policy for relation org_units`.
--
-- The fix is to express the rule with SECURITY DEFINER helpers, which read
-- `org_units` outside the policy (the same technique app_user_path() already
-- uses) instead of with an inline SELECT.

CREATE OR REPLACE FUNCTION app_is_leader_of_unit(p_unit_id uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM org_units
     WHERE id = p_unit_id
       AND leader_user_id = app_user_id()
       AND app_is_authenticated()
  );
$$;

-- True when the unit sits anywhere inside the subtree the caller leads.
CREATE OR REPLACE FUNCTION app_is_in_led_subtree(p_unit_id uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1
      FROM org_units target
      JOIN org_units led ON led.leader_user_id = app_user_id()
     WHERE target.id = p_unit_id
       AND target.path <@ led.path
       AND app_is_authenticated()
  );
$$;

GRANT EXECUTE ON FUNCTION app_is_leader_of_unit(uuid), app_is_in_led_subtree(uuid)
  TO goye_app;

DROP POLICY IF EXISTS org_units_write ON org_units;
CREATE POLICY org_units_write ON org_units FOR ALL
  USING (app_is_admin() OR app_is_in_led_subtree(id))
  WITH CHECK (
    app_is_admin()
    -- creating the level directly beneath a unit I lead
    OR app_is_leader_of_unit(parent_id)
    -- editing a unit inside the subtree I lead
    OR app_is_in_led_subtree(id)
  );

DROP POLICY IF EXISTS org_units_select ON org_units;
CREATE POLICY org_units_select ON org_units FOR SELECT
  USING (
    app_is_admin()
    OR path <@ app_user_path()
    OR app_is_in_led_subtree(id)
  );

-- users_write from 009 has the same defect: its subquery reads org_units, whose
-- policy then reads org_units again. Rewrite it against the helper.
DROP POLICY IF EXISTS users_write ON users;
CREATE POLICY users_write ON users FOR ALL
  USING (app_is_admin() OR app_is_in_led_subtree(org_unit_id))
  WITH CHECK (app_is_admin() OR app_is_in_led_subtree(org_unit_id));

-- app_user_led_unit_path() and app_is_authenticated() both read `users`, so give
-- them a policy-free path too (they are already SECURITY DEFINER).
GRANT EXECUTE ON FUNCTION app_user_led_unit_path() TO goye_app;

-- 011_leader_create_policy.sql
-- Why this exists: creating the level beneath your own unit failed with 42501
-- even though every API guard passed.
--
-- org_units_write's WITH CHECK called app_is_leader_of_unit(parent_id), and that
-- helper reads `org_units`. Under FORCE ROW LEVEL SECURITY the row being inserted
-- is not visible to that read, and the helper's own read is itself subject to the
-- policy — so the check evaluated false and the insert was refused.
--
-- The rule the policy should express is simply "the row I insert must sit
-- directly beneath a unit I lead". Expressing it as a scalar comparison against
-- the ltree path of the led unit avoids asking about another row mid-insert:

CREATE OR REPLACE FUNCTION app_led_unit_path() RETURNS ltree
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT ou.path
    FROM org_units ou
   WHERE ou.leader_user_id = app_user_id()
     AND app_is_authenticated()
   LIMIT 1;
$$;

GRANT EXECUTE ON FUNCTION app_led_unit_path() TO goye_app;

DROP POLICY IF EXISTS org_units_write ON org_units;
CREATE POLICY org_units_write ON org_units FOR ALL
  USING (
    app_is_admin()
    OR path <@ app_led_unit_path()
  )
  WITH CHECK (
    app_is_admin()
    -- create: the new row hangs directly off the unit I lead
    OR (parent_id IS NOT NULL AND subpath(path, 0, nlevel(path) - 1) = app_led_unit_path())
    -- update: the row stays inside the subtree I lead
    OR path <@ app_led_unit_path()
  );

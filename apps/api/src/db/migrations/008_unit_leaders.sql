-- 008_unit_leaders.sql
-- Who leads a unit, as a relationship rather than a name string.
--
-- 3.1 requires that each leader creates the level directly beneath them, so the
-- API needs to answer "is this user the leader of this unit (or of one above
-- it)?" without trusting the client. `users.org_unit_id` already says which unit
-- a person belongs to; this adds the notion of *leading* it, and keeps the
-- Phase 2 ADMIN-only rule for units that have no leader yet.

ALTER TABLE org_units ADD COLUMN IF NOT EXISTS leader_user_id uuid
  REFERENCES users(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS org_units_leader_idx ON org_units (leader_user_id);

CREATE OR REPLACE FUNCTION app_user_led_unit_path() RETURNS ltree
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT ou.path
    FROM users u
    JOIN org_units ou ON ou.leader_user_id = u.id
   WHERE u.id = app_user_id() AND u.is_active
   LIMIT 1;
$$;

GRANT EXECUTE ON FUNCTION app_user_led_unit_path() TO goye_app;

-- A unit may be created by Admin, or by the leader of the parent unit. Writing
-- the policy here (not just in the controller) is what the Master Spec requires:
-- access rules are enforced in the API **and** in PostgreSQL.
DROP POLICY IF EXISTS org_units_write ON org_units;
CREATE POLICY org_units_write ON org_units FOR ALL
  USING (
    app_is_admin()
    OR app_user_led_unit_path() IS NOT NULL AND path <@ app_user_led_unit_path()
  )
  WITH CHECK (
    app_is_admin()
    -- creating directly beneath the unit I lead
    OR (
      parent_id IS NOT NULL
      AND EXISTS (
        SELECT 1 FROM org_units p
         WHERE p.id = parent_id AND p.path = app_user_led_unit_path()
      )
    )
    -- editing a unit I lead (never re-parenting it; the move endpoint is Admin's)
    OR (
      parent_id IS NOT NULL
      AND path <@ app_user_led_unit_path()
      AND parent_id = (SELECT p.id FROM org_units p
                        WHERE p.path = subpath(app_user_led_unit_path(),
                                              0, nlevel(app_user_led_unit_path()) - 1))
    )
  );

-- Leaders read their own subtree; that already matches the Phase 2 policy, but
-- the leader of a unit must also see the unit itself even before anyone is
-- attached to it.
DROP POLICY IF EXISTS org_units_select ON org_units;
CREATE POLICY org_units_select ON org_units FOR SELECT
  USING (
    app_is_admin()
    OR path <@ app_user_path()
    OR path <@ app_user_led_unit_path()
  );

-- 009_leader_writes.sql
-- 3.1: a leader creates the level directly beneath them — the unit row AND the
-- account for the person who will lead it.
--
-- Access rules belong in the database as well as the API (Master Spec), so the
-- policies are widened here rather than merely relaxing a controller guard:
--   * a user may be created for a unit the caller LEADS (not for a sibling);
--   * the caller may then be attached as that unit's leader, because otherwise
--     nobody could ever hand over the unit they just created.

DROP POLICY IF EXISTS users_write ON users;
CREATE POLICY users_write ON users FOR ALL
  USING (
    app_is_admin()
    OR org_unit_id IS NOT NULL AND org_unit_id IN (
      SELECT id FROM org_units WHERE path <@ app_user_led_unit_path()
    )
  )
  WITH CHECK (
    app_is_admin()
    -- a new account belongs to the subtree the caller leads
    OR org_unit_id IS NOT NULL AND org_unit_id IN (
      SELECT id FROM org_units WHERE path <@ app_user_led_unit_path()
    )
  );

-- Attaching a leader is an UPDATE on org_units; the row-level policy from
-- 008 already permits editing a unit inside the caller's led subtree, and the
-- WITH CHECK there allows keeping the same parent.

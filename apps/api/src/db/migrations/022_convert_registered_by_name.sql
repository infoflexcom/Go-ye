-- 022_convert_registered_by_name.sql
-- "Who added this decision?" — surfaced on every convert read.
--
-- `registered_by_user_id` has been recorded since 001, but the API never
-- returned it, so a leader could see a decision in their subtree without
-- knowing who registered it. This snapshot column carries the recorder's
-- name alongside the id:
--
--  - The live join alone is not enough: an HQ Admin (org_unit_id NULL) who
--    registers a decision into a parish is outside that parish's users RLS
--    scope, so a parish/area leader joining `users` under their own token
--    would get NULL. The snapshot is taken at insert time, when the recorder
--    can always see their own user row.
--  - It also survives the recorder's account later being deleted
--    (registered_by_user_id SET NULL would otherwise erase the attribution).
--
-- Reads COALESCE the snapshot with the live join, so rows inserted by SQL
-- scripts (seed/demo) that never set the snapshot still resolve a name
-- wherever the caller may see the recorder.

ALTER TABLE converts ADD COLUMN IF NOT EXISTS registered_by_name text;

UPDATE converts c
   SET registered_by_name = u.name
  FROM users u
 WHERE u.id = c.registered_by_user_id
   AND c.registered_by_name IS NULL;

COMMENT ON COLUMN converts.registered_by_name IS
  'Display name of registered_by_user_id at insert time; who added this decision, visible to every leader whose subtree contains it.';

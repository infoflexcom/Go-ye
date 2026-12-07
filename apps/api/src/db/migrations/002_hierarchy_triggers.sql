-- 002_hierarchy_triggers.sql
-- Enforces the church hierarchy and maintains the ltree path.
--
-- Rules (from docs/MASTER_SPEC.md):
--   * Admin > Country > Region > Province > Zone > Area > Parish.
--   * A unit's parent must be exactly ONE level above it.
--   * Countries are roots (no parent). Everything else must have a parent.
--   * Moving a unit to a new parent rewrites its path AND every descendant's path,
--     in one statement, so visibility/roll-ups change immediately.

-- ---------------------------------------------------------------- level order
CREATE OR REPLACE FUNCTION org_level_rank(l org_level) RETURNS integer
LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE l
    WHEN 'country'  THEN 1
    WHEN 'region'   THEN 2
    WHEN 'province' THEN 3
    WHEN 'zone'     THEN 4
    WHEN 'area'     THEN 5
    WHEN 'parish'   THEN 6
  END;
$$;

-- ---------------------------------------------------------------- path builder
-- The path is derived from the parent path plus this row's uuid, so it is stable
-- across renames and unique by construction (uuids are unique). Readable codes live
-- in org_units.code for humans.
CREATE OR REPLACE FUNCTION org_unit_compute_path(p_parent_path ltree, p_id uuid)
RETURNS ltree LANGUAGE sql IMMUTABLE AS $$
  SELECT (COALESCE(p_parent_path, ''::ltree) || replace(p_id::text, '-', '_')::ltree);
$$;

-- ---------------------------------------------------------------- before insert/update
CREATE OR REPLACE FUNCTION org_units_before_write() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
  v_parent_level org_level;
  v_parent_path  ltree;
BEGIN
  IF NEW.parent_id IS NULL THEN
    IF NEW.level <> 'country' THEN
      RAISE EXCEPTION 'only a country may be a root org unit (level=%)', NEW.level
        USING ERRCODE = 'check_violation';
    END IF;
    NEW.path := org_unit_compute_path(NULL, NEW.id);
  ELSE
    SELECT level, path INTO v_parent_level, v_parent_path
      FROM org_units WHERE id = NEW.parent_id;

    IF NOT FOUND THEN
      RAISE EXCEPTION 'parent org unit % does not exist', NEW.parent_id
        USING ERRCODE = 'foreign_key_violation';
    END IF;

    -- exactly one level above
    IF org_level_rank(NEW.level) <> org_level_rank(v_parent_level) + 1 THEN
      RAISE EXCEPTION 'invalid hierarchy: a % cannot be a child of a % (parent must be exactly one level above)',
        NEW.level, v_parent_level
        USING ERRCODE = 'check_violation';
    END IF;

    NEW.path := org_unit_compute_path(v_parent_path, NEW.id);
  END IF;

  NEW.updated_at := now();
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS org_units_before_write_trg ON org_units;
CREATE TRIGGER org_units_before_write_trg
  BEFORE INSERT OR UPDATE OF parent_id, level ON org_units
  FOR EACH ROW EXECUTE FUNCTION org_units_before_write();

-- updated_at for plain edits (name/address/...) without touching path logic
CREATE OR REPLACE FUNCTION touch_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN NEW.updated_at := now(); RETURN NEW; END $$;

DROP TRIGGER IF EXISTS org_units_touch_trg ON org_units;
CREATE TRIGGER org_units_touch_trg
  BEFORE UPDATE ON org_units
  FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- ---------------------------------------------------------------- move subtree
-- Called after a parent change: rewrite this row's path (done in BEFORE trigger)
-- and cascade the new prefix onto every descendant in one UPDATE.
CREATE OR REPLACE FUNCTION org_units_move_subtree() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.path IS DISTINCT FROM OLD.path THEN
    UPDATE org_units
       SET path = NEW.path || subpath(path, nlevel(OLD.path))
     WHERE path <@ OLD.path
       AND id <> NEW.id;
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS org_units_move_subtree_trg ON org_units;
CREATE TRIGGER org_units_move_subtree_trg
  AFTER UPDATE OF path ON org_units
  FOR EACH ROW EXECUTE FUNCTION org_units_move_subtree();

-- ---------------------------------------------------------------- guards
-- A unit may not be moved under its own descendant (would create a cycle/loop).
CREATE OR REPLACE FUNCTION org_units_prevent_cycle() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.parent_id IS NOT NULL THEN
    IF EXISTS (
      SELECT 1 FROM org_units
       WHERE id = NEW.parent_id AND path <@ OLD.path
    ) THEN
      RAISE EXCEPTION 'cannot move org unit % under its own descendant', NEW.id
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS org_units_prevent_cycle_trg ON org_units;
CREATE TRIGGER org_units_prevent_cycle_trg
  BEFORE UPDATE OF parent_id ON org_units
  FOR EACH ROW EXECUTE FUNCTION org_units_prevent_cycle();

-- A level change that would orphan children is refused: children must stay exactly
-- one level below. (Changing a unit's own level is otherwise allowed.)
CREATE OR REPLACE FUNCTION org_units_check_children_levels() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE bad integer;
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.level IS DISTINCT FROM OLD.level THEN
    SELECT count(*) INTO bad
      FROM org_units c
     WHERE c.parent_id = NEW.id
       AND org_level_rank(c.level) <> org_level_rank(NEW.level) + 1;
    IF bad > 0 THEN
      RAISE EXCEPTION 'cannot change level of % : % child unit(s) would be at the wrong depth',
        NEW.id, bad USING ERRCODE = 'check_violation';
    END IF;
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS org_units_check_children_trg ON org_units;
CREATE TRIGGER org_units_check_children_trg
  BEFORE UPDATE OF level ON org_units
  FOR EACH ROW EXECUTE FUNCTION org_units_check_children_levels();

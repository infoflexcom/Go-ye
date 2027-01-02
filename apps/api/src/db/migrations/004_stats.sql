-- 004_stats.sql
-- Roll-ups: direct counts (rows owned by the unit) and total counts
-- (the unit plus everything below it), maintained incrementally so numbers
-- change the moment a convert is created or a unit is moved.
--
-- unit_stats is a cache. The API always recomputes from converts/members for
-- dashboards, so a stale cache can never produce a wrong number, and the
-- hierarchy test suite asserts cache == ground truth.

CREATE OR REPLACE FUNCTION compute_unit_stats(p_unit_id uuid)
RETURNS TABLE (
  direct_converts integer,
  total_converts  integer,
  direct_members  integer,
  total_members   integer,
  by_stage        jsonb
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  WITH u AS (SELECT path FROM org_units WHERE id = p_unit_id),
  subtree AS (SELECT id FROM org_units, u WHERE org_units.path <@ u.path)
  SELECT
    (SELECT count(*)::int FROM converts WHERE owner_org_unit_id = p_unit_id AND status = 'active'),
    (SELECT count(*)::int FROM converts WHERE owner_org_unit_id IN (SELECT id FROM subtree) AND status = 'active'),
    (SELECT count(*)::int FROM members  WHERE org_unit_id = p_unit_id AND is_active),
    (SELECT count(*)::int FROM members  WHERE org_unit_id IN (SELECT id FROM subtree) AND is_active),
    COALESCE((
      SELECT jsonb_object_agg(stage, n)
        FROM (
          SELECT stage::text AS stage, count(*)::int AS n
            FROM converts
           WHERE owner_org_unit_id IN (SELECT id FROM subtree)
             AND status = 'active'
           GROUP BY stage
        ) s
    ), '{}'::jsonb);
$$;

CREATE OR REPLACE FUNCTION refresh_unit_stats(p_unit_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
DECLARE
  v_path ltree;
BEGIN
  IF p_unit_id IS NULL THEN RETURN; END IF;

  SELECT path INTO v_path FROM org_units WHERE id = p_unit_id;
  IF v_path IS NULL THEN RETURN; END IF;

  -- the unit itself and every ancestor (a count affects all roll-ups above it)
  INSERT INTO unit_stats AS us (unit_id, direct_converts, total_converts,
                                direct_members, total_members, by_stage, refreshed_at)
  SELECT o.id, s.direct_converts, s.total_converts, s.direct_members,
         s.total_members, s.by_stage, now()
    FROM org_units o
    CROSS JOIN LATERAL compute_unit_stats(o.id) s
   WHERE o.path @> v_path
  ON CONFLICT (unit_id) DO UPDATE
    SET direct_converts = EXCLUDED.direct_converts,
        total_converts  = EXCLUDED.total_converts,
        direct_members  = EXCLUDED.direct_members,
        total_members   = EXCLUDED.total_members,
        by_stage        = EXCLUDED.by_stage,
        refreshed_at    = EXCLUDED.refreshed_at;
END $$;

-- Rebuild every unit's row (used by the seeder and by the move trigger's subtree pass).
CREATE OR REPLACE FUNCTION refresh_all_unit_stats()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  INSERT INTO unit_stats AS us (unit_id, direct_converts, total_converts,
                                direct_members, total_members, by_stage, refreshed_at)
  SELECT o.id, s.direct_converts, s.total_converts, s.direct_members,
         s.total_members, s.by_stage, now()
    FROM org_units o
    CROSS JOIN LATERAL compute_unit_stats(o.id) s
  ON CONFLICT (unit_id) DO UPDATE
    SET direct_converts = EXCLUDED.direct_converts,
        total_converts  = EXCLUDED.total_converts,
        direct_members  = EXCLUDED.direct_members,
        total_members   = EXCLUDED.total_members,
        by_stage        = EXCLUDED.by_stage,
        refreshed_at    = EXCLUDED.refreshed_at;
END $$;

-- ---------------------------------------------------------------- converts triggers
CREATE OR REPLACE FUNCTION converts_stats_sync() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM refresh_unit_stats(OLD.owner_org_unit_id);
    RETURN OLD;
  END IF;
  PERFORM refresh_unit_stats(NEW.owner_org_unit_id);
  IF TG_OP = 'UPDATE' AND NEW.owner_org_unit_id IS DISTINCT FROM OLD.owner_org_unit_id THEN
    PERFORM refresh_unit_stats(OLD.owner_org_unit_id);
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS converts_stats_sync_trg ON converts;
CREATE TRIGGER converts_stats_sync_trg
  AFTER INSERT OR UPDATE OF owner_org_unit_id, status OR DELETE ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_stats_sync();

-- ---------------------------------------------------------------- members triggers
CREATE OR REPLACE FUNCTION members_stats_sync() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    PERFORM refresh_unit_stats(OLD.org_unit_id);
    RETURN OLD;
  END IF;
  PERFORM refresh_unit_stats(NEW.org_unit_id);
  IF TG_OP = 'UPDATE' AND NEW.org_unit_id IS DISTINCT FROM OLD.org_unit_id THEN
    PERFORM refresh_unit_stats(OLD.org_unit_id);
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS members_stats_sync_trg ON members;
CREATE TRIGGER members_stats_sync_trg
  AFTER INSERT OR UPDATE OF org_unit_id, is_active OR DELETE ON members
  FOR EACH ROW EXECUTE FUNCTION members_stats_sync();

-- ---------------------------------------------------------------- move a unit = refresh both sides
CREATE OR REPLACE FUNCTION org_units_stats_sync() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF TG_OP = 'UPDATE' AND NEW.path IS DISTINCT FROM OLD.path THEN
    -- Old and new ancestors both lose/gain the subtree; the moved unit's own
    -- roll-up is unchanged but refresh it anyway so refreshed_at is honest.
    PERFORM refresh_all_unit_stats();
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS org_units_stats_sync_trg ON org_units;
CREATE TRIGGER org_units_stats_sync_trg
  AFTER UPDATE OF path ON org_units
  FOR EACH ROW EXECUTE FUNCTION org_units_stats_sync();

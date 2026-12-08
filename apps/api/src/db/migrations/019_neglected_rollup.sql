-- 019_neglected_rollup.sql
-- The last live count on the dashboard, and the one that took longest.
--
-- "Neglected" is a convert older than a week that nobody has contacted. It was
-- computed on every dashboard load by scanning the subtree and excluding the
-- contacted set - 9.9s for a single country on the 1,000,000-convert fixture, and
-- the reason my first pass at Phase 5.2 still missed the budget after the other
-- counts were cached. It is a per-unit scalar, so it belongs in unit_stats with
-- the rest of them.
--
-- It depends on `contacted_24h`, so the two must be computed from the same pass:
-- neglected = (active converts older than 7 days) - (of those, already contacted).
-- Counting "contacted within 24h" against the whole subtree would be right only
-- if every convert were older than a week, so the two are computed together here.
ALTER TABLE unit_stats
  ADD COLUMN IF NOT EXISTS neglected_count integer NOT NULL DEFAULT 0;

-- The return type gains a column, and PostgreSQL cannot change that in place.
DROP FUNCTION IF EXISTS compute_unit_stats(uuid);

CREATE FUNCTION compute_unit_stats(p_unit_id uuid)
RETURNS TABLE (
  direct_converts integer, total_converts  integer,
  direct_members  integer, total_members   integer,
  by_stage        jsonb,
  new_this_week   integer, new_this_month  integer,
  baptised_count  integer, contacted_24h   integer,
  neglected_count integer
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  WITH u AS (SELECT path FROM org_units WHERE id = p_unit_id),
  subtree AS (SELECT id FROM org_units, u WHERE org_units.path <@ u.path),
  conv AS (
    SELECT c.id, c.stage, c.created_at, c.decision_date
      FROM converts c
     WHERE c.owner_org_unit_id IN (SELECT id FROM subtree) AND c.status = 'active'
  ),
  contacted AS (
    SELECT DISTINCT c.id
      FROM conv c
      LEFT JOIN followup_logs  l ON l.convert_id = c.id
      LEFT JOIN followup_tasks t ON t.convert_id = c.id AND t.status = 'done'
     WHERE COALESCE(l.created_at, t.completed_at, t.due_at) IS NOT NULL
       AND COALESCE(l.created_at, t.completed_at, t.due_at) <= c.decision_date + interval '24 hours'
  )
  SELECT
    (SELECT count(*)::int FROM converts WHERE owner_org_unit_id = p_unit_id AND status = 'active'),
    (SELECT count(*)::int FROM conv),
    (SELECT count(*)::int FROM members WHERE org_unit_id = p_unit_id AND is_active),
    (SELECT count(*)::int FROM members
      WHERE org_unit_id IN (SELECT id FROM subtree) AND is_active),
    COALESCE((
      SELECT jsonb_object_agg(stage, n)
        FROM (SELECT stage::text AS stage, count(*)::int AS n FROM conv GROUP BY stage) s
    ), '{}'::jsonb),
    (SELECT count(*)::int FROM conv WHERE created_at > now() - interval '7 days'),
    (SELECT count(*)::int FROM conv WHERE created_at > now() - interval '30 days'),
    (SELECT count(*)::int FROM conv WHERE stage IN ('Baptised', 'Planted in Parish')),
    (SELECT count(*)::int FROM contacted),
    -- Older than a week and never contacted. Written as NOT EXISTS over the
    -- activity tables rather than `NOT IN (SELECT id FROM contacted)`: same answer,
    -- but it does not materialise half a million ids to check membership against
    -- (measured 2.45s -> 1.62s for one country at 1,000,000 converts).
    (SELECT count(*)::int FROM conv c2
      WHERE c2.decision_date < now() - interval '7 days'
        AND NOT EXISTS (SELECT 1 FROM followup_logs l2 WHERE l2.convert_id = c2.id)
        AND NOT EXISTS (
          SELECT 1 FROM followup_tasks t2
           WHERE t2.convert_id = c2.id AND t2.status = 'done'
             AND COALESCE(t2.completed_at, t2.due_at) <= c2.decision_date + interval '24 hours'));
$$;

-- Carry the new column through both refresh paths.
CREATE OR REPLACE FUNCTION refresh_unit_stats(p_unit_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
DECLARE
  v_path ltree;
BEGIN
  IF p_unit_id IS NULL THEN RETURN; END IF;
  SELECT path INTO v_path FROM org_units WHERE id = p_unit_id;
  IF v_path IS NULL THEN RETURN; END IF;

  INSERT INTO unit_stats AS us (unit_id, direct_converts, total_converts,
                                direct_members, total_members, by_stage,
                                new_this_week, new_this_month, baptised_count,
                                contacted_24h, neglected_count, refreshed_at)
  SELECT o.id, s.direct_converts, s.total_converts, s.direct_members,
         s.total_members, s.by_stage, s.new_this_week, s.new_this_month,
         s.baptised_count, s.contacted_24h, s.neglected_count, now()
    FROM org_units o
    CROSS JOIN LATERAL compute_unit_stats(o.id) s
   WHERE o.path @> v_path
  ON CONFLICT (unit_id) DO UPDATE
    SET direct_converts = EXCLUDED.direct_converts,
        total_converts  = EXCLUDED.total_converts,
        direct_members  = EXCLUDED.direct_members,
        total_members   = EXCLUDED.total_members,
        by_stage        = EXCLUDED.by_stage,
        new_this_week   = EXCLUDED.new_this_week,
        new_this_month  = EXCLUDED.new_this_month,
        baptised_count  = EXCLUDED.baptised_count,
        contacted_24h   = EXCLUDED.contacted_24h,
        neglected_count = EXCLUDED.neglected_count,
        refreshed_at    = EXCLUDED.refreshed_at;
END $$;

CREATE OR REPLACE FUNCTION refresh_all_unit_stats()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  INSERT INTO unit_stats AS us (unit_id, direct_converts, total_converts,
                                direct_members, total_members, by_stage,
                                new_this_week, new_this_month, baptised_count,
                                contacted_24h, neglected_count, refreshed_at)
  SELECT o.id, s.direct_converts, s.total_converts, s.direct_members,
         s.total_members, s.by_stage, s.new_this_week, s.new_this_month,
         s.baptised_count, s.contacted_24h, s.neglected_count, now()
    FROM org_units o
    CROSS JOIN LATERAL compute_unit_stats(o.id) s
  ON CONFLICT (unit_id) DO UPDATE
    SET direct_converts = EXCLUDED.direct_converts,
        total_converts  = EXCLUDED.total_converts,
        direct_members  = EXCLUDED.direct_members,
        total_members   = EXCLUDED.total_members,
        by_stage        = EXCLUDED.by_stage,
        new_this_week   = EXCLUDED.new_this_week,
        new_this_month  = EXCLUDED.new_this_month,
        baptised_count  = EXCLUDED.baptised_count,
        contacted_24h   = EXCLUDED.contacted_24h,
        neglected_count = EXCLUDED.neglected_count,
        refreshed_at    = EXCLUDED.refreshed_at;
END $$;

GRANT EXECUTE ON FUNCTION compute_unit_stats(uuid) TO goye_app;
GRANT EXECUTE ON FUNCTION refresh_unit_stats(uuid) TO goye_app;

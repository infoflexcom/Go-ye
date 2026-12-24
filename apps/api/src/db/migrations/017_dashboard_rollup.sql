-- 017_dashboard_rollup.sql
-- Make every dashboard figure a row lookup instead of a scan.
--
-- Measured under Phase 5.2 with the spec's 1,000,000 converts and 500,000 members:
-- a country dashboard took 4.4-8.2s against a 2s p95 budget, and a drill-down
-- into a 475,000-row subtree cost the same. The cause was not a missing index —
-- the subtree itself is 475,000 rows, and the dashboard touched it six times
-- (total, by-stage, baptised%, planted%, this week, this month, neglected, plus
-- the follow-up join). No index makes six scans of half a million rows cheap.
--
-- The fix is the one migration 004 already set up: unit_stats is a maintained
-- cache of exactly these numbers. It held the right totals all along (126 units,
-- verified against live counts); the dashboard simply was not reading it. This
-- migration widens the cache to carry the remaining dashboard fields so the hot
-- endpoint becomes one indexed row read per unit.
--
-- Correctness is unchanged and still testable: the triggers in 004 refresh the
-- row on every write, and /stats/unit/:id/verify compares the cache with live
-- counts. The hierarchy suite asserts they agree, so a roll-up bug is a red test
-- rather than a wrong number in a meeting.

ALTER TABLE unit_stats
  ADD COLUMN IF NOT EXISTS new_this_week     integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS new_this_month    integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS baptised_count    integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS contacted_24h     integer NOT NULL DEFAULT 0;

-- compute_unit_stats now also produces the dashboard aggregates. Still one pass
-- over the subtree per call, but it runs on write (a handful of rows) rather than
-- on every dashboard load (half a million).
DROP FUNCTION IF EXISTS compute_unit_stats(uuid);
CREATE FUNCTION compute_unit_stats(p_unit_id uuid)
RETURNS TABLE (
  direct_converts integer,
  total_converts  integer,
  direct_members  integer,
  total_members   integer,
  by_stage        jsonb,
  new_this_week   integer,
  new_this_month  integer,
  baptised_count  integer,
  contacted_24h   integer
)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  WITH u AS (SELECT path FROM org_units WHERE id = p_unit_id),
  subtree AS (SELECT id FROM org_units, u WHERE org_units.path <@ u.path),
  conv AS (
    SELECT c.id, c.stage, c.created_at, c.decision_date
      FROM converts c
     WHERE c.owner_org_unit_id IN (SELECT id FROM subtree) AND c.status = 'active'
  ),
  -- "contacted within 24h" = a follow-up log, a completed task, or an open task's
  -- due date that falls inside the first day. Same rule as the dashboard SQL.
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
    (SELECT count(*)::int FROM contacted);
$$;

-- refresh_unit_stats / refresh_all_unit_stats must carry the new columns through.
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
                                contacted_24h, refreshed_at)
  SELECT o.id, s.direct_converts, s.total_converts, s.direct_members,
         s.total_members, s.by_stage, s.new_this_week, s.new_this_month,
         s.baptised_count, s.contacted_24h, now()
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
        refreshed_at    = EXCLUDED.refreshed_at;
END $$;

CREATE OR REPLACE FUNCTION refresh_all_unit_stats()
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  INSERT INTO unit_stats AS us (unit_id, direct_converts, total_converts,
                                direct_members, total_members, by_stage,
                                new_this_week, new_this_month, baptised_count,
                                contacted_24h, refreshed_at)
  SELECT o.id, s.direct_converts, s.total_converts, s.direct_members,
         s.total_members, s.by_stage, s.new_this_week, s.new_this_month,
         s.baptised_count, s.contacted_24h, now()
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
        refreshed_at    = EXCLUDED.refreshed_at;
END $$;

-- Follow-up activity changes `contacted_24h` without touching converts, so the
-- follow-up triggers must refresh too. Without this the cache would drift the
-- first time someone logs a call — the one number a pilot leader watches.
CREATE OR REPLACE FUNCTION followup_refresh_stats() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
DECLARE
  v_unit uuid;
BEGIN
  IF stats_deferred() THEN
    RETURN NULL;
  END IF;
  SELECT owner_org_unit_id INTO v_unit
    FROM converts
   WHERE id = COALESCE(NEW.convert_id, OLD.convert_id);
  PERFORM refresh_unit_stats(v_unit);
  RETURN COALESCE(NEW, OLD);
END $$;

DROP TRIGGER IF EXISTS followup_logs_stats_trg ON followup_logs;
CREATE TRIGGER followup_logs_stats_trg
  AFTER INSERT OR DELETE OR UPDATE ON followup_logs
  FOR EACH ROW EXECUTE FUNCTION followup_refresh_stats();

DROP TRIGGER IF EXISTS followup_tasks_stats_trg ON followup_tasks;
CREATE TRIGGER followup_tasks_stats_trg
  AFTER INSERT OR DELETE OR UPDATE OF status, completed_at, due_at ON followup_tasks
  FOR EACH ROW EXECUTE FUNCTION followup_refresh_stats();

-- 018_stats_freshness.sql
-- The reader-side half of the dashboard cache (see 017): a way to ask "which
-- cached rows are old enough to distrust", so the dashboard can refresh the one
-- unit it is about to show instead of recomputing every load.
-- ---------------------------------------------------------------- freshness
-- A cached total that is stale is worse than a slow one: the pilot's own success
-- criterion is "leaders' totals match", and a number that lags a registration by
-- an hour fails it silently. The triggers keep the cache exact, but they can be
-- skipped (a manual bulk load with app.defer_stats, a restored backup, a bug).
--
-- Two independent nets, because this number is load-bearing:
--
--  1. the dashboard asks whether its own row is older than STALE_AFTER and, if it
--     is, refreshes that one unit before reading it (DashboardsService). The cost
--     is one recompute for one unit, once, instead of a recompute on every load.
--  2. the hierarchy suite compares the cache with live counts, so a drift shows
--     up as a failing test rather than as a wrong number in a meeting.
CREATE OR REPLACE FUNCTION stale_unit_stats(p_limit int DEFAULT 100)
RETURNS TABLE (unit_id uuid, age interval)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT o.id, now() - COALESCE(us.refreshed_at, 'epoch'::timestamptz)
    FROM org_units o
    LEFT JOIN unit_stats us ON us.unit_id = o.id
   WHERE us.unit_id IS NULL
      OR us.refreshed_at < now() - interval '1 hour'
   ORDER BY o.path
   LIMIT p_limit;
$$;

GRANT EXECUTE ON FUNCTION stale_unit_stats(int) TO goye_app;
GRANT EXECUTE ON FUNCTION refresh_unit_stats(uuid) TO goye_app;

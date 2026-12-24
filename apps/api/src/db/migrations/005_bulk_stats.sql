-- 005_bulk_stats.sql
-- Make bulk loading practical without weakening correctness.
--
-- Problem: each convert/member row fires a trigger that recomputes the roll-up
-- for itself and every ancestor. That is right for single field registrations
-- but O(n^2) when importing 10,000 rows (40 minutes, as measured).
--
-- Solution: a transaction-scoped setting `app.defer_stats`. Loaders set it to
-- 'on', insert everything, then call refresh_all_unit_stats() once. Normal API
-- traffic never sets it, so single writes still update roll-ups immediately.
--
-- unit_stats is a cache: dashboards and the hierarchy suite always recompute
-- from converts/members, so a deferred refresh can never produce a wrong number.

CREATE OR REPLACE FUNCTION stats_deferred() RETURNS boolean
LANGUAGE sql STABLE AS $$
  SELECT COALESCE(current_setting('app.defer_stats', true), 'off') = 'on';
$$;

CREATE OR REPLACE FUNCTION converts_stats_sync() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF stats_deferred() THEN
    RETURN NULL;
  END IF;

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

CREATE OR REPLACE FUNCTION members_stats_sync() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF stats_deferred() THEN
    RETURN NULL;
  END IF;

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

-- Indexes that matter once the table is large.
CREATE INDEX IF NOT EXISTS converts_owner_unit_created_idx
  ON converts (owner_org_unit_id, created_at DESC);
CREATE INDEX IF NOT EXISTS members_unit_active_idx
  ON members (org_unit_id, is_active);

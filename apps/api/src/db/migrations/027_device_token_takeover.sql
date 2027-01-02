-- 027: push token takeover, and the stale-token purge.
--
-- Why a function. A phone's push token belongs to whoever last signed in on it.
-- When someone else signs in, the phone must be able to move that token to the
-- new person. Row-level security rightly refuses a plain UPDATE of another
-- user's row, and widening the policy would let any account read or delete
-- other people's push endpoints. So the one cross-user step lives in a narrow
-- SECURITY DEFINER function that does exactly this and nothing else:
--   * it acts only for the caller (app_user_id()), never for a user named in
--     its arguments;
--   * it writes an audit row on every takeover (old user, new user, time, and
--     never the token value);
--   * the policy on device_tokens is unchanged, so reads, lists and deletes of
--     another user's token still return nothing.
--
-- Owner assumption (same as DATABASE_ADMIN_URL, which asJob relies on): the
-- schema owner bypasses row-level security. The function is owned by that role.

-- ---------------------------------------------------------------- freshness
-- A token is "refreshed" each time its phone registers. last_seen is that
-- clock (the purge reads it); updated_at records the last change of owner.
ALTER TABLE device_tokens
  ADD COLUMN IF NOT EXISTS updated_at timestamptz NOT NULL DEFAULT now();

-- ---------------------------------------------------------------- takeover
-- Returns what happened: 'created', 'refreshed' (same owner), or 'taken_over'.
CREATE OR REPLACE FUNCTION device_token_register(p_token text, p_platform text)
RETURNS text
LANGUAGE plpgsql
VOLATILE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  me      uuid := app_user_id();
  now_ts  timestamptz := app_now();
  row_id  uuid;
  owner   uuid;
BEGIN
  IF me IS NULL THEN
    RAISE EXCEPTION 'device_token_register: no signed-in user' USING ERRCODE = '42501';
  END IF;

  LOOP
    SELECT d.id, d.user_id INTO row_id, owner
      FROM device_tokens d
     WHERE d.token = p_token
       FOR UPDATE;

    IF FOUND THEN
      IF owner = me THEN
        UPDATE device_tokens
           SET last_seen = now_ts, platform = p_platform
         WHERE id = row_id;
        RETURN 'refreshed';
      END IF;

      -- Takeover: the phone has changed hands. The previous owner's record is
      -- not read back to anyone; the audit row is the only trace, and it holds
      -- no token value.
      UPDATE device_tokens
         SET user_id = me,
             platform = p_platform,
             last_seen = now_ts,
             updated_at = now_ts
       WHERE id = row_id;

      INSERT INTO audit_logs (actor_user_id, action, entity, entity_id, details, created_at)
      VALUES (
        me,
        'device_token.takeover',
        'device_tokens',
        row_id,
        jsonb_build_object(
          'from_user_id', owner,
          'to_user_id', me,
          'at', now_ts
        ),
        now_ts
      );
      RETURN 'taken_over';
    END IF;

    -- Not there yet: insert. If a concurrent request inserted the same token
    -- first, DO NOTHING returns no row and the loop re-reads it under FOR UPDATE.
    INSERT INTO device_tokens (user_id, token, platform, last_seen, updated_at)
    VALUES (me, p_token, p_platform, now_ts, now_ts)
    ON CONFLICT (token) DO NOTHING
    RETURNING id INTO row_id;

    IF FOUND THEN
      RETURN 'created';
    END IF;
  END LOOP;
END;
$$;

REVOKE ALL ON FUNCTION device_token_register(text, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION device_token_register(text, text) TO goye_app;

-- ---------------------------------------------------------------- purge
-- Tokens not refreshed within the retention window are removed. The window is
-- the device_tokens row of retention_policy (60 days). Only rows that have gone
-- quiet are touched: a phone that registers on every sign-in stays current.
-- It runs as the job role (dispatch), not as the app role, so it is not granted.
INSERT INTO retention_policy (table_name, retain_days, only_inactive, rationale) VALUES
  ('device_tokens', 60, true,
   'Push endpoints not refreshed for 60 days are removed. A phone that signs in again registers a fresh token.')
ON CONFLICT (table_name) DO NOTHING;

CREATE OR REPLACE FUNCTION device_tokens_purge_stale() RETURNS integer
LANGUAGE plpgsql
VOLATILE
SET search_path = public
AS $$
DECLARE
  days integer;
  removed integer;
BEGIN
  SELECT retain_days INTO days FROM retention_policy WHERE table_name = 'device_tokens';
  IF days IS NULL THEN
    RAISE EXCEPTION 'device_tokens has no retention_policy row';
  END IF;
  DELETE FROM device_tokens
   WHERE last_seen < app_now() - make_interval(days => days);
  GET DIAGNOSTICS removed = ROW_COUNT;
  RETURN removed;
END;
$$;

REVOKE ALL ON FUNCTION device_tokens_purge_stale() FROM PUBLIC;

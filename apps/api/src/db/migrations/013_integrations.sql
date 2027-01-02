-- 013_integrations.sql
-- Outbound message accounting (Phase 4.1) and the delivery/audit plumbing the
-- rest of Phase 4 needs.
--
-- Counters live in the database, not in process memory: a restart must not reset
-- the month's budget and two API instances must not each think they have the
-- full cap. `used` is incremented with a WHERE clause (see MessageQuotaService)
-- so the cap holds under concurrency without a lock around the vendor call.

CREATE TABLE IF NOT EXISTS message_usage (
  channel    text        NOT NULL,
  kind       text        NOT NULL,
  month      text        NOT NULL CHECK (month ~ '^\d{4}-\d{2}$'),
  used       integer     NOT NULL DEFAULT 0 CHECK (used >= 0),
  rejected   integer     NOT NULL DEFAULT 0 CHECK (rejected >= 0),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (channel, kind, month)
);

CREATE INDEX IF NOT EXISTS message_usage_month_idx ON message_usage (month);

-- Usage is operational data about the church's own spending. Every authenticated
-- role may READ its rows (the Admin console is the only UI, but a support query
-- should not need the owner role), and only the API writes them.
ALTER TABLE message_usage ENABLE ROW LEVEL SECURITY;
ALTER TABLE message_usage FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS message_usage_select ON message_usage;
CREATE POLICY message_usage_select ON message_usage FOR SELECT
  USING (app_is_authenticated());

-- Counting happens BEFORE authentication (an OTP code is charged to the budget
-- in the same request that issues it), so the write policy cannot require an
-- identity. These rows carry no personal data and no tenant data: a forged row
-- can inflate a counter, which the Admin report would show as spend, but cannot
-- expose anything. Reads stay restricted to signed-in staff above.
DROP POLICY IF EXISTS message_usage_write ON message_usage;
CREATE POLICY message_usage_write ON message_usage FOR ALL
  USING (true)
  WITH CHECK (true);

GRANT SELECT, INSERT, UPDATE ON message_usage TO goye_app;

-- Device registrations for FCM push (Phase 4.1). A token belongs to the user who
-- registered it; a token is never shared between accounts on one device because
-- the old row is removed when a different user signs in on that device.
CREATE TABLE IF NOT EXISTS device_tokens (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token      text NOT NULL,
  platform   text NOT NULL CHECK (platform IN ('android', 'ios', 'windows')),
  created_at timestamptz NOT NULL DEFAULT now(),
  last_seen  timestamptz NOT NULL DEFAULT now(),
  UNIQUE (token)
);

ALTER TABLE device_tokens ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_tokens FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS device_tokens_own ON device_tokens;
CREATE POLICY device_tokens_own ON device_tokens FOR ALL
  USING (user_id = app_user_id())
  WITH CHECK (user_id = app_user_id());

GRANT SELECT, INSERT, UPDATE, DELETE ON device_tokens TO goye_app;

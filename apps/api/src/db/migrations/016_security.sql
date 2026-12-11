-- 016_security.sql
-- Security hardening (Phase 4.4): account lockout, an audit trail of access to
-- personal data, and the server-side security settings that must survive a
-- misconfiguration.

-- ------------------------------------------------------- account lockout
-- Failures are counted in the database, not in memory: a restart must not reset a
-- brute-force attempt, and two API instances must not each allow "one more go".
-- Lockout is time-boxed (LOCKOUT_MINUTES) so a user who mistypes four times is not
-- locked out permanently — the point is to make guessing 6 digits expensive, not
-- to punish typos.
ALTER TABLE users ADD COLUMN IF NOT EXISTS failed_logins integer NOT NULL DEFAULT 0;
ALTER TABLE users ADD COLUMN IF NOT EXISTS locked_until timestamptz;
ALTER TABLE users ADD COLUMN IF NOT EXISTS last_login_at timestamptz;

CREATE INDEX IF NOT EXISTS users_locked_idx ON users (locked_until)
  WHERE locked_until IS NOT NULL;

-- ------------------------------------------------------- access audit
-- `audit_logs` already exists with (actor, action, entity, entity_id, details).
-- Phase 4.4 adds a covering index for the two queries the audit screen runs:
-- "what happened to this person" and "what did this user look at".
CREATE INDEX IF NOT EXISTS audit_logs_entity_idx
  ON audit_logs (entity, entity_id, created_at DESC);
CREATE INDEX IF NOT EXISTS audit_logs_actor_idx
  ON audit_logs (actor_user_id, created_at DESC);

-- A read audit is a personal-data store of its own, so it is bounded: the details
-- carry the record id and the action, never a name, a phone number or a body.
-- The retention policy (015) already ages audit_logs at 7 years.

-- ------------------------------------------------------- security settings
-- Values the API refuses to boot without in production. Kept as a table so a
-- deployment can audit what it is running with; the values here are the safe
-- defaults, not secrets.
CREATE TABLE IF NOT EXISTS security_settings (
  key        text PRIMARY KEY,
  value      text NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT now()
);

INSERT INTO security_settings (key, value) VALUES
  ('min_password_length',     '12'),
  ('lockout_threshold',       '5'),
  ('lockout_minutes',         '15'),
  ('access_token_minutes',    '15'),
  ('refresh_token_days',      '30'),
  ('require_https',           'true')
ON CONFLICT (key) DO NOTHING;

ALTER TABLE security_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE security_settings FORCE ROW LEVEL SECURITY;

-- Readable by any signed-in user (the app shows "locked for 15 minutes"), written
-- by Admin only.
DROP POLICY IF EXISTS security_settings_select ON security_settings;
CREATE POLICY security_settings_select ON security_settings FOR SELECT
  USING (app_is_authenticated());

DROP POLICY IF EXISTS security_settings_write ON security_settings;
CREATE POLICY security_settings_write ON security_settings FOR ALL
  USING (app_is_admin())
  WITH CHECK (app_is_admin());

GRANT SELECT ON security_settings TO goye_app;
GRANT UPDATE ON users TO goye_app;

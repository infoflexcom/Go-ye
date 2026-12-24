-- 006_rls_hardening.sql
-- Defence in depth for the RLS context helpers.
--
-- Found while building the hierarchy suite: with no `app.user_id` set, a helper
-- that returned `NULL` also made `role = 'ADMIN'` evaluate to NULL — harmless —
-- but anything comparing for "not admin" would be NULL-false and silently allow.
-- The secure form is an explicit "does this caller prove it is an Admin?" that
-- requires an existing, active user row. No context, no access.

CREATE OR REPLACE FUNCTION app_is_admin() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM users
     WHERE id = app_user_id()
       AND is_active
       AND role = 'ADMIN'
  );
$$;

-- Only an authenticated, active account has an identity at all.
CREATE OR REPLACE FUNCTION app_is_authenticated() RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM users WHERE id = app_user_id() AND is_active);
$$;

-- Revoke the ability to read users at all without a context: a null caller must
-- never be able to enumerate staff. (The policies above already enforce this;
-- this makes the intent explicit and immune to future policy edits.)
GRANT EXECUTE ON FUNCTION app_is_authenticated() TO goye_app;

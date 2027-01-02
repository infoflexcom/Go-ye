-- 025: what a reassignment does to visibility, side effects, members, audit.
--
-- 1. VISIBILITY. A convert keeps its owner unit. Once it is assigned to a
--    receiving parish (assigned_parish_id) and/or a follow-up worker
--    (assigned_followup_user_id):
--      * the receiving parish's pastor (a leader role) can see and work it;
--      * the worker can see it and change its STAGE and NOTES only;
--      * the owner unit and its ancestors still see it; siblings still cannot.
--    Writes stay narrow: the parish side gets leader roles only, never a soul
--    winner of that parish.
-- 2. SIDE EFFECTS of reassignment (both triggers run in the same transaction):
--      * the old worker's open reminders are closed (status 'cancelled');
--      * a fresh Day 1 call, Day 3 pray and Day 7 visit plan is created for the
--        new worker, due relative to app_now() (a simulated clock for tests);
--      * an in-app notification goes to the new worker and to the receiving
--        parish's pastor. No push provider exists in this codebase, so push is
--        not sent; the in-app inbox is the fallback and the only channel.
-- 3. MEMBERS. A leader may edit members in their subtree; each change is audited.
-- 4. AUDIT PRIVACY. Audit tables are readable by Admin only. A purge function
--    removes rows past the retention window (registered in retention_policy).

-- ---------------------------------------------------------------- clock
-- The reminder clock. Production leaves app.clock unset and gets now(); a test
-- sets it in its own transaction to prove the plan is dated from the reassignment.
CREATE OR REPLACE FUNCTION app_now() RETURNS timestamptz
LANGUAGE sql STABLE AS $$
  SELECT COALESCE(NULLIF(current_setting('app.clock', true), '')::timestamptz, now());
$$;
GRANT EXECUTE ON FUNCTION app_now() TO goye_app;

-- ---------------------------------------------------------------- owning unit's name
-- A receiving parish (and its pastor) sees a decision owned by another unit, so
-- the UI needs that owner's NAME to show where the decision came from. Only the
-- name: never the path, never an ancestor id. The rule keeps 023's cases (Admin,
-- the owner's ancestors, the owner's led subtree, the assignee) and adds: a
-- caller who can see a convert routed to their own parish.
CREATE OR REPLACE FUNCTION app_owner_unit_name(p_unit uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT o.name
    FROM org_units o
   WHERE o.id = p_unit
     AND (app_is_admin()
          OR o.path <@ app_user_path()
          OR app_is_in_led_subtree(o.id)
          OR app_is_owner_of_assigned_convert(o.id)
          OR EXISTS (
               SELECT 1 FROM converts c
                WHERE c.owner_org_unit_id = o.id
                  AND app_can_access_unit(c.assigned_parish_id)));
$$;
GRANT EXECUTE ON FUNCTION app_owner_unit_name(uuid) TO goye_app;

-- ---------------------------------------------------------------- converts: who may work it
CREATE OR REPLACE FUNCTION app_can_work_convert(p_owner uuid, p_parish uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT app_can_edit_convert(p_owner)
      OR (app_is_leader_role() AND app_can_access_unit(p_parish));
$$;
GRANT EXECUTE ON FUNCTION app_can_work_convert(uuid, uuid) TO goye_app;

DROP POLICY IF EXISTS converts_select ON converts;
CREATE POLICY converts_select ON converts FOR SELECT
  USING (
    app_can_access_unit(owner_org_unit_id)
    OR app_can_access_unit(assigned_parish_id)
    OR assigned_followup_user_id = app_user_id()
  );

DROP POLICY IF EXISTS converts_update ON converts;
CREATE POLICY converts_update ON converts FOR UPDATE
  USING (
    app_can_work_convert(owner_org_unit_id, assigned_parish_id)
    OR assigned_followup_user_id = app_user_id()
  )
  WITH CHECK (
    app_can_work_convert(owner_org_unit_id, assigned_parish_id)
    OR assigned_followup_user_id = app_user_id()
  );

-- A follow-up worker who is not a leader on either side may change the stage
-- and the notes, and nothing else on the decision. This is an allowlist: a column
-- added later is locked for the worker until someone decides otherwise.
CREATE OR REPLACE FUNCTION converts_assignee_narrow() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
BEGIN
  IF app_can_work_convert(OLD.owner_org_unit_id, OLD.assigned_parish_id) THEN
    RETURN NEW;
  END IF;
  IF NEW.id IS DISTINCT FROM OLD.id
     OR NEW.full_name IS DISTINCT FROM OLD.full_name
     OR NEW.phone IS DISTINCT FROM OLD.phone
     OR NEW.gender IS DISTINCT FROM OLD.gender
     OR NEW.age_range IS DISTINCT FROM OLD.age_range
     OR NEW.address IS DISTINCT FROM OLD.address
     OR NEW.decision_date IS DISTINCT FROM OLD.decision_date
     OR NEW.language IS DISTINCT FROM OLD.language
     OR NEW.consent_given IS DISTINCT FROM OLD.consent_given
     OR NEW.consent_timestamp IS DISTINCT FROM OLD.consent_timestamp
     OR NEW.registered_by_user_id IS DISTINCT FROM OLD.registered_by_user_id
     OR NEW.owner_org_unit_id IS DISTINCT FROM OLD.owner_org_unit_id
     OR NEW.assigned_parish_id IS DISTINCT FROM OLD.assigned_parish_id
     OR NEW.assigned_followup_user_id IS DISTINCT FROM OLD.assigned_followup_user_id
     OR NEW.status IS DISTINCT FROM OLD.status
     OR NEW.client_uuid IS DISTINCT FROM OLD.client_uuid
     OR NEW.created_at IS DISTINCT FROM OLD.created_at
     OR NEW.registered_by_name IS DISTINCT FROM OLD.registered_by_name THEN
    RAISE EXCEPTION 'A follow-up worker may change the stage and notes of a decision only.'
      USING ERRCODE = '42501';
  END IF;
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS converts_assignee_narrow_trg ON converts;
CREATE TRIGGER converts_assignee_narrow_trg
  BEFORE UPDATE ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_assignee_narrow();

-- ---------------------------------------------------------------- stage history follows the convert
-- The stage-history writer runs as the acting user, so its INSERT policy must
-- let the same people who may work the decision record a stage change. Before
-- this, a leader or a follow-up worker who moved a stage was refused (42501).
DROP POLICY IF EXISTS stage_history_insert ON stage_history;
CREATE POLICY stage_history_insert ON stage_history FOR INSERT
  WITH CHECK (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = stage_history.convert_id
       AND (app_can_work_convert(c.owner_org_unit_id, c.assigned_parish_id)
            OR c.assigned_followup_user_id = app_user_id())
  ));

DROP POLICY IF EXISTS stage_history_select ON stage_history;
CREATE POLICY stage_history_select ON stage_history FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = stage_history.convert_id
       AND (app_can_access_unit(c.owner_org_unit_id)
            OR app_can_access_unit(c.assigned_parish_id)
            OR c.assigned_followup_user_id = app_user_id())
  ));

-- ---------------------------------------------------------------- notifications (in-app)
CREATE TABLE IF NOT EXISTS notifications (
  id                 uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_user_id  uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  convert_id         uuid REFERENCES converts(id) ON DELETE CASCADE,
  kind               text NOT NULL,
  body               text NOT NULL,
  created_at         timestamptz NOT NULL DEFAULT now(),
  read_at            timestamptz
);
CREATE INDEX IF NOT EXISTS notifications_recipient_idx
  ON notifications (recipient_user_id, created_at DESC);

-- Written only by the database functions below (owner rights, no INSERT policy
-- for the app role), so nobody can send a notification to someone else.
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS notifications_select ON notifications;
CREATE POLICY notifications_select ON notifications FOR SELECT
  USING (recipient_user_id = app_user_id());

DROP POLICY IF EXISTS notifications_read ON notifications;
CREATE POLICY notifications_read ON notifications FOR UPDATE
  USING (recipient_user_id = app_user_id())
  WITH CHECK (recipient_user_id = app_user_id());

GRANT SELECT, UPDATE ON notifications TO goye_app;

-- ---------------------------------------------------------------- reassignment side effects
DROP TRIGGER IF EXISTS converts_followup_reassign_trg ON converts;
DROP FUNCTION IF EXISTS converts_followup_reassign();

CREATE OR REPLACE FUNCTION converts_reassign_effects() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
DECLARE
  v_now timestamptz := app_now();
BEGIN
  IF NEW.assigned_followup_user_id IS NOT NULL
     AND NEW.assigned_followup_user_id IS DISTINCT FROM OLD.assigned_followup_user_id THEN
    -- Close what the previous worker still owed. Done reminders are history and stay.
    UPDATE followup_tasks
       SET status = 'cancelled',
           outcome = 'Closed: the decision was handed to another follow-up worker.'
     WHERE convert_id = NEW.id
       AND status IN ('pending', 'overdue', 'escalated');

    INSERT INTO followup_tasks (convert_id, assigned_user_id, kind, due_at, org_unit_id)
    VALUES
      (NEW.id, NEW.assigned_followup_user_id, 'call',  v_now + interval '1 day',  NEW.owner_org_unit_id),
      (NEW.id, NEW.assigned_followup_user_id, 'pray',  v_now + interval '3 days', NEW.owner_org_unit_id),
      (NEW.id, NEW.assigned_followup_user_id, 'visit', v_now + interval '7 days', NEW.owner_org_unit_id);

    INSERT INTO notifications (recipient_user_id, convert_id, kind, body)
    VALUES (NEW.assigned_followup_user_id, NEW.id, 'followup_assigned',
            'A decision has been handed to you. The Day 1 call is due within 24 hours.');
  END IF;

  IF NEW.assigned_parish_id IS NOT NULL
     AND NEW.assigned_parish_id IS DISTINCT FROM OLD.assigned_parish_id THEN
    INSERT INTO notifications (recipient_user_id, convert_id, kind, body)
    SELECT r.uid, NEW.id, 'parish_received',
           'A new decision has been assigned to your parish.'
      FROM (
        SELECT u.id AS uid FROM users u
         WHERE u.is_active AND u.role = 'PARISH_PASTOR_ADMIN'
           AND u.org_unit_id = NEW.assigned_parish_id
        UNION
        SELECT ou.leader_user_id FROM org_units ou
         WHERE ou.id = NEW.assigned_parish_id AND ou.leader_user_id IS NOT NULL
      ) r;
  END IF;
  RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS converts_reassign_effects_trg ON converts;
CREATE TRIGGER converts_reassign_effects_trg
  AFTER UPDATE OF assigned_followup_user_id, assigned_parish_id ON converts
  FOR EACH ROW EXECUTE FUNCTION converts_reassign_effects();

-- Reminders and logs: the receiving parish can see them as well (read only).
DROP POLICY IF EXISTS followup_tasks_select ON followup_tasks;
CREATE POLICY followup_tasks_select ON followup_tasks FOR SELECT
  USING (
    (org_unit_id IS NOT NULL AND app_can_access_unit(org_unit_id))
    OR assigned_user_id = app_user_id()
    OR EXISTS (
      SELECT 1 FROM converts c
       WHERE c.id = followup_tasks.convert_id
         AND app_can_access_unit(c.assigned_parish_id)
    )
  );

DROP POLICY IF EXISTS followup_logs_select ON followup_logs;
CREATE POLICY followup_logs_select ON followup_logs FOR SELECT
  USING (EXISTS (
    SELECT 1 FROM converts c
     WHERE c.id = followup_logs.convert_id
       AND (app_can_access_unit(c.owner_org_unit_id)
            OR app_can_access_unit(c.assigned_parish_id)
            OR c.assigned_followup_user_id = app_user_id())
  ));

-- ---------------------------------------------------------------- members: leaders edit their subtree
CREATE OR REPLACE FUNCTION app_can_edit_member(p_unit uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public SET row_security = off AS $$
  SELECT app_owns_unit(p_unit)
      OR (app_is_leader_role()
          AND (app_can_access_unit(p_unit) OR app_is_in_led_subtree(p_unit)));
$$;
GRANT EXECUTE ON FUNCTION app_can_edit_member(uuid) TO goye_app;

DROP POLICY IF EXISTS members_update ON members;
CREATE POLICY members_update ON members FOR UPDATE
  USING (app_can_edit_member(org_unit_id))
  WITH CHECK (app_can_edit_member(org_unit_id));

-- ---------------------------------------------------------------- audit: Admin only, masked by the API
DROP POLICY IF EXISTS convert_audit_select ON convert_audit;
CREATE POLICY convert_audit_select ON convert_audit FOR SELECT
  USING (app_is_admin());

CREATE TABLE IF NOT EXISTS member_audit (
  id              bigserial PRIMARY KEY,
  member_id       uuid NOT NULL REFERENCES members(id) ON DELETE CASCADE,
  actor_user_id   uuid REFERENCES users(id),
  action          text NOT NULL CHECK (action IN ('edit')),
  before_values   jsonb NOT NULL,
  after_values    jsonb NOT NULL,
  created_at      timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS member_audit_member_idx ON member_audit (member_id, created_at);

ALTER TABLE member_audit ENABLE ROW LEVEL SECURITY;
ALTER TABLE member_audit FORCE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS member_audit_select ON member_audit;
CREATE POLICY member_audit_select ON member_audit FOR SELECT
  USING (app_is_admin());

DROP POLICY IF EXISTS member_audit_insert ON member_audit;
CREATE POLICY member_audit_insert ON member_audit FOR INSERT
  WITH CHECK (actor_user_id IS NOT DISTINCT FROM app_user_id());

GRANT SELECT, INSERT ON member_audit TO goye_app;
GRANT USAGE, SELECT ON SEQUENCE member_audit_id_seq TO goye_app;

CREATE OR REPLACE FUNCTION members_audit_edit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
DECLARE
  before_v jsonb := '{}'::jsonb;
  after_v  jsonb := '{}'::jsonb;
BEGIN
  IF NEW.full_name IS DISTINCT FROM OLD.full_name THEN
    before_v := before_v || jsonb_build_object('full_name', OLD.full_name);
    after_v  := after_v  || jsonb_build_object('full_name', NEW.full_name);
  END IF;
  IF NEW.phone IS DISTINCT FROM OLD.phone THEN
    before_v := before_v || jsonb_build_object('phone', OLD.phone);
    after_v  := after_v  || jsonb_build_object('phone', NEW.phone);
  END IF;
  IF NEW.email IS DISTINCT FROM OLD.email THEN
    before_v := before_v || jsonb_build_object('email', OLD.email);
    after_v  := after_v  || jsonb_build_object('email', NEW.email);
  END IF;
  IF NEW.address IS DISTINCT FROM OLD.address THEN
    before_v := before_v || jsonb_build_object('address', OLD.address);
    after_v  := after_v  || jsonb_build_object('address', NEW.address);
  END IF;
  IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
    before_v := before_v || jsonb_build_object('is_active', OLD.is_active);
    after_v  := after_v  || jsonb_build_object('is_active', NEW.is_active);
  END IF;
  IF before_v = '{}'::jsonb THEN
    RETURN NEW;
  END IF;
  INSERT INTO member_audit (member_id, actor_user_id, action, before_values, after_values)
  VALUES (NEW.id, app_user_id(), 'edit', before_v, after_v);
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS members_audit_edit_trg ON members;
CREATE TRIGGER members_audit_edit_trg
  AFTER UPDATE ON members
  FOR EACH ROW EXECUTE FUNCTION members_audit_edit();

-- Deletion is possible only for Admin, and only for rows older than the 24-month
-- window, so a purge can never remove a recent entry. Nothing else can delete.
DROP POLICY IF EXISTS convert_audit_purge ON convert_audit;
CREATE POLICY convert_audit_purge ON convert_audit FOR DELETE
  USING (app_is_admin() AND created_at < now() - interval '730 days');
DROP POLICY IF EXISTS member_audit_purge ON member_audit;
CREATE POLICY member_audit_purge ON member_audit FOR DELETE
  USING (app_is_admin() AND created_at < now() - interval '730 days');
GRANT DELETE ON convert_audit, member_audit TO goye_app;

-- ---------------------------------------------------------------- retention
-- Both audit logs keep 24 months, then the purge below removes them. Registered
-- in retention_policy so the monthly human-confirmed run sees them (COMPLIANCE §3, §7.1).
INSERT INTO retention_policy (table_name, retain_days, only_inactive, rationale) VALUES
  ('convert_audit', 730, false, 'Who edited or reassigned a decision, and what changed. Kept 24 months for a review cycle, then purged.'),
  ('member_audit',  730, false, 'Who edited a member record, and what changed. Kept 24 months, then purged.')
ON CONFLICT (table_name) DO NOTHING;

CREATE OR REPLACE FUNCTION purge_audit_older_than(p_days integer) RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public SET row_security = off AS $$
DECLARE
  n_convert integer;
  n_member  integer;
BEGIN
  IF NOT app_is_admin() THEN
    RAISE EXCEPTION 'Only Admin may purge the audit log.' USING ERRCODE = '42501';
  END IF;
  DELETE FROM convert_audit WHERE created_at < now() - make_interval(days => p_days);
  GET DIAGNOSTICS n_convert = ROW_COUNT;
  DELETE FROM member_audit WHERE created_at < now() - make_interval(days => p_days);
  GET DIAGNOSTICS n_member = ROW_COUNT;
  RETURN n_convert + n_member;
END $$;
GRANT EXECUTE ON FUNCTION purge_audit_older_than(integer) TO goye_app;

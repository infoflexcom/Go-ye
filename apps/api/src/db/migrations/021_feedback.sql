-- 021_feedback.sql
-- In-app feedback and the feature-request log (Phase 8.3).
--
-- Two tables, because they are two different jobs:
--
--   feedback       — a message a user sends from inside the app. It may be a
--                    defect report, a question, a complaint or praise. It is
--                    answered by a person, and the sender is told that.
--   feature_request — an idea for something the product does not do yet. These
--                    are read together, counted, and decided on in batches;
--                    nobody is waiting on a reply.
--
-- Keeping them apart means the Admin inbox can show "12 answered, 3 waiting"
-- without a status filter pretending an idea is a support ticket, and the
-- feature log can be grouped by hint votes without a message body in the way.

-- ---------------------------------------------------------------- feedback
CREATE TABLE IF NOT EXISTS feedback (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),

  -- Who sent it. Kept nullable-with-SET NULL rather than ON DELETE CASCADE: if a
  -- user is erased (015 privacy), the church still needs to know a defect was
  -- reported and what was done about it. The message is anonymised in the sense
  -- that it no longer points at a person; the body may still mention one, which
  -- is why erasure of a person's data is a manual step (see MAINTENANCE).
  user_id       uuid REFERENCES users (id) ON DELETE SET NULL,

  -- Captured at send time rather than joined later, so the inbox still shows who
  -- this person was and where they serve if the account is later moved or erased.
  user_name     text NOT NULL,
  user_role     text NOT NULL,

  -- Unit is a snapshot too, and nullable because Admin belongs to no unit.
  org_unit_id   uuid REFERENCES org_units (id) ON DELETE SET NULL,
  org_unit_path ltree,

  -- 'bug' | 'question' | 'praise' | 'complaint' | 'other'. Not an enum type:
  -- a new category should be a constraint change, not a migration of a type
  -- shared with other tables. The API validates against the same list.
  category      text NOT NULL DEFAULT 'other',

  -- The message. Bounded in the API as well; the bound here is the backstop.
  body          text NOT NULL,

  -- The screen the user was on when they tapped the button. A free-text route
  -- name is enough to find the screen, and is what an engineer actually needs.
  screen        text,

  -- Release the app reported itself as (from pubspec / installer). Lets a
  -- defect be tied to a build without a separate build table.
  app_version   text,

  -- Admin's side of the conversation. `status = 'new'` means nobody has looked
  -- at it yet, which is what the inbox sorts on.
  status        text NOT NULL DEFAULT 'new',
  admin_note    text,
  handled_by    uuid REFERENCES users (id) ON DELETE SET NULL,
  handled_at    timestamptz,

  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT feedback_category_check
    CHECK (category IN ('bug', 'question', 'praise', 'complaint', 'other')),
  CONSTRAINT feedback_status_check
    CHECK (status IN ('new', 'in_progress', 'answered', 'closed')),
  CONSTRAINT feedback_body_len
    CHECK (char_length(body) BETWEEN 1 AND 4000)
);

-- The inbox's default view: newest unhandled first.
CREATE INDEX IF NOT EXISTS feedback_inbox_idx
  ON feedback (status, created_at DESC);

-- "What has this user told us before" — used when reading a report.
CREATE INDEX IF NOT EXISTS feedback_user_idx
  ON feedback (user_id, created_at DESC)
  WHERE user_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS feedback_unit_idx
  ON feedback USING gist (org_unit_path)
  WHERE org_unit_path IS NOT NULL;

-- --------------------------------------------------------- feature_request
CREATE TABLE IF NOT EXISTS feature_request (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       uuid REFERENCES users (id) ON DELETE SET NULL,
  user_name     text NOT NULL,
  user_role     text NOT NULL,
  org_unit_id   uuid REFERENCES org_units (id) ON DELETE SET NULL,
  org_unit_path ltree,

  title         text NOT NULL,
  detail        text NOT NULL DEFAULT '',

  -- 'proposed' | 'planned' | 'declined' | 'shipped'. 'shipped' carries the
  -- release it went out in, so the log answers "did my idea ever get built".
  status        text NOT NULL DEFAULT 'proposed',
  shipped_in    text,
  admin_note    text,

  -- Maintained from feature_request_vote by the API. A denormalised count is
  -- what the log sorts on; the vote table is what makes it true.
  vote_count    integer NOT NULL DEFAULT 1,

  created_at    timestamptz NOT NULL DEFAULT now(),
  updated_at    timestamptz NOT NULL DEFAULT now(),

  CONSTRAINT feature_request_status_check
    CHECK (status IN ('proposed', 'planned', 'declined', 'shipped')),
  CONSTRAINT feature_request_title_len
    CHECK (char_length(title) BETWEEN 3 AND 200),
  CONSTRAINT feature_request_detail_len
    CHECK (char_length(detail) <= 4000)
);

-- The log's default view: most-wanted first, then newest.
CREATE INDEX IF NOT EXISTS feature_request_log_idx
  ON feature_request (status, vote_count DESC, created_at DESC);

-- ------------------------------------------------------- feature_request_vote
-- A separate table, because "at most one vote per user per idea" cannot be
-- expressed on feature_request itself: the unique index that looks obvious,
-- ON (user_id, id), is vacuous — `id` is the primary key, so no two rows could
-- collide whatever the user. The constraint has to live on a table where the
-- (idea, voter) pair *can* repeat.
CREATE TABLE IF NOT EXISTS feature_request_vote (
  feature_request_id uuid NOT NULL
    REFERENCES feature_request (id) ON DELETE CASCADE,
  user_id            uuid NOT NULL
    REFERENCES users (id) ON DELETE CASCADE,
  created_at         timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (feature_request_id, user_id)
);

-- ---------------------------------------------------------------- RLS
ALTER TABLE feedback             ENABLE ROW LEVEL SECURITY;
ALTER TABLE feature_request      ENABLE ROW LEVEL SECURITY;
ALTER TABLE feature_request_vote ENABLE ROW LEVEL SECURITY;
ALTER TABLE feedback             FORCE ROW LEVEL SECURITY;
ALTER TABLE feature_request      FORCE ROW LEVEL SECURITY;
ALTER TABLE feature_request_vote FORCE ROW LEVEL SECURITY;

-- A user may read their own feedback and nothing else. Admin reads everything,
-- because the inbox is where it is read.
DROP POLICY IF EXISTS feedback_select ON feedback;
CREATE POLICY feedback_select ON feedback FOR SELECT
  USING (app_is_admin() OR user_id = app_user_id());

-- Anyone signed in may send feedback. The WITH CHECK pins user_id to the caller:
-- without it a client could file a message as somebody else. Admin bypasses it
-- so a seed or a migration can backfill.
DROP POLICY IF EXISTS feedback_insert ON feedback;
CREATE POLICY feedback_insert ON feedback FOR INSERT
  WITH CHECK (app_is_admin() OR user_id = app_user_id());

-- Only Admin may change a message's status or note; the sender cannot edit what
-- they said after the fact (they can send another message).
DROP POLICY IF EXISTS feedback_update ON feedback;
CREATE POLICY feedback_update ON feedback FOR UPDATE
  USING (app_is_admin())
  WITH CHECK (app_is_admin());

-- Feature requests follow the same shape: your own, or Admin's.
DROP POLICY IF EXISTS feature_request_select ON feature_request;
CREATE POLICY feature_request_select ON feature_request FOR SELECT
  USING (app_is_admin() OR user_id = app_user_id());

DROP POLICY IF EXISTS feature_request_insert ON feature_request;
CREATE POLICY feature_request_insert ON feature_request FOR INSERT
  WITH CHECK (app_is_admin() OR user_id = app_user_id());

DROP POLICY IF EXISTS feature_request_update ON feature_request;
CREATE POLICY feature_request_update ON feature_request FOR UPDATE
  USING (app_is_admin())
  WITH CHECK (app_is_admin());

-- A vote is public within the product: the log shows how many people want an
-- idea, so every signed-in user may count them, and may add only their own.
DROP POLICY IF EXISTS feature_request_vote_select ON feature_request_vote;
CREATE POLICY feature_request_vote_select ON feature_request_vote FOR SELECT
  USING (app_is_authenticated());

DROP POLICY IF EXISTS feature_request_vote_insert ON feature_request_vote;
CREATE POLICY feature_request_vote_insert ON feature_request_vote FOR INSERT
  WITH CHECK (app_is_admin() OR user_id = app_user_id());

DROP POLICY IF EXISTS feature_request_vote_delete ON feature_request_vote;
CREATE POLICY feature_request_vote_delete ON feature_request_vote FOR DELETE
  USING (app_is_admin() OR user_id = app_user_id());

GRANT SELECT, INSERT ON feedback        TO goye_app;
GRANT UPDATE (status, admin_note, handled_by, handled_at, updated_at)
  ON feedback TO goye_app;
GRANT SELECT, INSERT ON feature_request TO goye_app;
GRANT UPDATE (status, shipped_in, admin_note, vote_count, updated_at)
  ON feature_request TO goye_app;
GRANT SELECT, INSERT, DELETE ON feature_request_vote TO goye_app;

-- Touching a row should not require every caller to remember updated_at.
CREATE OR REPLACE FUNCTION feedback_touch() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS feedback_touch ON feedback;
CREATE TRIGGER feedback_touch BEFORE UPDATE ON feedback
  FOR EACH ROW EXECUTE FUNCTION feedback_touch();

DROP TRIGGER IF EXISTS feature_request_touch ON feature_request;
CREATE TRIGGER feature_request_touch BEFORE UPDATE ON feature_request
  FOR EACH ROW EXECUTE FUNCTION feedback_touch();

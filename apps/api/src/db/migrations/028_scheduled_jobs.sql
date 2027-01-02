-- 028: scheduled jobs.
--
-- Push dispatch runs every minute on every API instance, so two instances can
-- pick up the same notification. The lock is a committed claim in the row
-- itself: the dispatcher moves pending rows to 'sending' (with the claim time) in
-- its own short transaction, and FOR UPDATE SKIP LOCKED means a second run never
-- sees a claimed row. A claim is released when the run finishes the row, or when
-- the run throws (so a retry sends it). A claim left by a crashed process is
-- reclaimed after 10 minutes: that is the only case where a notification can be
-- sent twice, and it needs a crash in the middle of a send.

ALTER TABLE notifications
  DROP CONSTRAINT IF EXISTS notifications_push_status_check;
ALTER TABLE notifications
  ADD CONSTRAINT notifications_push_status_check
  CHECK (push_status IN ('pending', 'sending', 'sent', 'failed'));

ALTER TABLE notifications
  ADD COLUMN IF NOT EXISTS push_claimed_at timestamptz;

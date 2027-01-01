-- 026: push status on the in-app notification.
--
-- The in-app row (written by the reassignment triggers, migration 025) is always
-- the fallback. push_status records where its push stands:
--   pending  not delivered yet: no real push provider, no device, the monthly push
--            cap is reached, or not yet dispatched. Kept, so it goes out later.
--   sent     accepted by the push provider for at least one device.
--   failed   refused on every attempt, up to the cap.
-- Devices are the existing device_tokens table (migration 013). Delivery goes
-- through MessagingService, the one door for outbound messages (quota applies).
ALTER TABLE notifications
  ADD COLUMN IF NOT EXISTS push_status text NOT NULL DEFAULT 'pending'
    CHECK (push_status IN ('pending', 'sent', 'failed')),
  ADD COLUMN IF NOT EXISTS push_attempts integer NOT NULL DEFAULT 0;

CREATE INDEX IF NOT EXISTS notifications_push_pending_idx
  ON notifications (created_at) WHERE push_status = 'pending';

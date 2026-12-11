-- Phase 6.2: forced password change on first sign-in.
--
-- Why this is a database flag and not "the admin is told to change it":
--
-- The first Admin account is created by an operator from a script, and the
-- password it uses has to travel to that person somehow — a chat message, a
-- provisioning ticket, a shell history. Every one of those is a second copy of
-- a credential that controls the whole church's data (Admin bypasses every RLS
-- policy). A deployment where that password stays live is a deployment that was
-- already compromised at the moment it was created, however carefully the
-- channel was chosen.
--
-- So: the account starts with `must_change_password = true`, the API hands out a
-- session that can do *only* the change, and the flag clears when a password the
-- operator chose has been set. The bootstrap password is then worthless.
--
-- The `password_changed_at` column is separate from `updated_at` on purpose:
-- `updated_at` moves for a display-name edit, and a compliance answer to "when
-- was this credential last rotated?" must not be confused by that.

ALTER TABLE users
  ADD COLUMN IF NOT EXISTS must_change_password boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS password_changed_at timestamptz;

COMMENT ON COLUMN users.must_change_password IS
  'Set by the bootstrap/provisioning path. While true the API issues a restricted '
  'token that may only call POST /auth/password/change.';

COMMENT ON COLUMN users.password_changed_at IS
  'When the current password was chosen by its owner. NULL for accounts that only '
  'have an operator-issued password.';

-- Bootstrapped accounts are exactly the ones with an operator-issued password.
-- Backfilling is deliberately conservative: existing rows are left alone (they are
-- test fixtures and pilot accounts whose passwords their owners chose), so this
-- migration changes no existing session.
CREATE INDEX IF NOT EXISTS users_must_change_password_idx
  ON users (id)
  WHERE must_change_password;

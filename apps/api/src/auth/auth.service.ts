import {
  BadRequestException,
  ForbiddenException,
  Inject,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { DbService, RequestUser } from '../db/db.service';
import { SmsProvider, SMS_PROVIDER } from './sms.provider';
import {
  generateOtp,
  generateRefreshToken,
  hashMatches,
  normalizePhone,
  sha256,
} from './auth.tokens';

const OTP_TTL_MINUTES = Number(process.env.OTP_TTL_MINUTES ?? 10);
const OTP_MAX_ATTEMPTS = Number(process.env.OTP_MAX_ATTEMPTS ?? 5);
const REFRESH_TTL_DAYS = Number(process.env.REFRESH_TTL_DAYS ?? 30);
/** Wrong passwords before an account is locked, and for how long (Phase 4.4). */
const LOCKOUT_THRESHOLD = Number(process.env.LOCKOUT_THRESHOLD ?? 5);
const LOCKOUT_MINUTES = Number(process.env.LOCKOUT_MINUTES ?? 15);

export interface TokenPair {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}

/** What login/verify hand back: tokens plus the profile the app renders. */
export interface AuthResult extends TokenPair {
  user: SessionUser;
  /**
   * True when the account still has an operator-issued password (Phase 6.2).
   * The client must route to the change-password screen and nothing else; the
   * access token it holds is restricted to that one endpoint, so honouring the
   * flag is a convenience, not the security boundary.
   */
  mustChangePassword: boolean;
}

export interface SessionUser {
  id: string;
  name: string;
  phone: string | null;
  email: string | null;
  role: string;
  orgUnitId: string | null;
  mustChangePassword?: boolean;
}

@Injectable()
export class AuthService {
  constructor(
    private readonly db: DbService,
    private readonly jwt: JwtService,
    @Inject(SMS_PROVIDER) private readonly sms: SmsProvider,
  ) {}

  // ------------------------------------------------------------------ OTP
  /**
   * Send a login code. Always behaves the same for unknown numbers so the
   * endpoint cannot be used to enumerate staff phone numbers.
   */
  async requestOtp(
    rawPhone: string,
  ): Promise<{ sent: true; expiresInSeconds: number }> {
    const phone = normalizePhone(rawPhone);
    const code = generateOtp();

    // Pre-authentication: there is no identity yet, so these two reads run on the
    // privileged connection. Both touch only the caller's own phone number.
    const exists = await this.db.asSystemWrite(async (c) => {
      // The INSERT also creates the challenge row, but only when the number
      // belongs to an active account (unknown numbers get no row and no SMS).
      await c.query(
        `INSERT INTO otp_codes (phone, code_hash, expires_at, attempts)
         SELECT $1::text, $2::text, now() + ($3::int || ' minutes')::interval, 0
         WHERE EXISTS (SELECT 1 FROM users WHERE phone = $1::text AND is_active)`,
        [phone, sha256(code), OTP_TTL_MINUTES],
      );
      const found = await c.query<{ exists: boolean }>(
        'SELECT EXISTS (SELECT 1 FROM users WHERE phone = $1::text AND is_active) AS exists',
        [phone],
      );
      return found.rows[0]?.exists ?? false;
    });

    if (exists) {
      await this.sms.send(
        phone,
        `Your Go-Ye login code is ${code}. It expires in ${OTP_TTL_MINUTES} minutes.`,
      );
    }
    return { sent: true, expiresInSeconds: OTP_TTL_MINUTES * 60 };
  }

  async verifyOtp(rawPhone: string, code: string): Promise<AuthResult> {
    const phone = normalizePhone(rawPhone);
    const rows = await this.db.asSystem((c) =>
      c
        .query<{
          id: string;
          code_hash: string;
          attempts: number;
          expired: boolean;
        }>(
          `SELECT id, code_hash, attempts, expires_at < now() AS expired
           FROM otp_codes
          WHERE phone = $1 AND consumed_at IS NULL
          ORDER BY created_at DESC
          LIMIT 1`,
          [phone],
        )
        .then((r) => r.rows),
    );

    const challenge = rows[0];
    if (!challenge) throw new UnauthorizedException('Request a code first.');
    if (challenge.expired)
      throw new UnauthorizedException({
        code: 'code_expired',
        message: 'Code expired.',
      });
    if (challenge.attempts >= OTP_MAX_ATTEMPTS) {
      throw new UnauthorizedException('Too many attempts. Request a new code.');
    }
    if (!hashMatches(challenge.code_hash, code)) {
      await this.db.asSystemWrite((c) =>
        c.query('UPDATE otp_codes SET attempts = attempts + 1 WHERE id = $1', [
          challenge.id,
        ]),
      );
      throw new UnauthorizedException({
        code: 'invalid_code',
        message: 'Invalid code.',
      });
    }

    await this.db.asSystemWrite((c) =>
      c.query('UPDATE otp_codes SET consumed_at = now() WHERE id = $1', [
        challenge.id,
      ]),
    );

    const user = await this.findActiveUserByPhone(phone);
    if (!user)
      throw new UnauthorizedException({
        code: 'no_account_for_number',
        message: 'No account for this number.',
      });
    return this.buildAuthResult(user);
  }

  // ------------------------------------------------------- email + password
  async loginWithPassword(
    email: string,
    password: string,
  ): Promise<AuthResult> {
    const user = await this.db.asSystem(async (c) => {
      const res = await c.query<{
        id: string;
        role: string;
        org_unit_id: string | null;
        password_hash: string | null;
        is_active: boolean;
        must_change_password: boolean;
      }>(
        `SELECT id, role, org_unit_id, password_hash, is_active, must_change_password
           FROM users WHERE lower(email) = lower($1)`,
        [email],
      );
      return res.rows[0];
    });
    // Same error for unknown email and wrong password (no account enumeration).
    if (!user || !user.is_active || !user.password_hash) {
      throw new UnauthorizedException({
        code: 'invalid_credentials',
        message: 'Invalid credentials.',
      });
    }

    // Lockout is checked before the hash comparison: a locked account does not
    // spend 100 ms of bcrypt per guess, and the answer is the same either way.
    const locked = await this.db.asSystem(async (c) => {
      const res = await c.query<{ locked: boolean; until: string | null }>(
        `SELECT locked_until IS NOT NULL AND locked_until > now() AS locked,
                locked_until::text AS until
           FROM users WHERE id = $1`,
        [user.id],
      );
      return res.rows[0];
    });
    if (locked?.locked) {
      throw new ForbiddenException({
        code: 'account_locked',
        message:
          'Account locked after too many failed attempts. Try again later, or ask an Admin to unlock it.',
      });
    }

    const ok = await bcrypt.compare(password, user.password_hash);
    if (!ok) {
      // Counted in the database so a restart cannot reset a brute-force attempt.
      await this.db.asSystemWrite(async (c) => {
        await c.query(
          `UPDATE users
              SET failed_logins = failed_logins + 1,
                  locked_until = CASE
                    WHEN failed_logins + 1 >= $2::int
                      THEN now() + ($3::int || ' minutes')::interval
                    ELSE locked_until
                  END
            WHERE id = $1`,
          [user.id, LOCKOUT_THRESHOLD, LOCKOUT_MINUTES],
        );
        await c
          .query(
            `INSERT INTO audit_logs (actor_user_id, action, entity, entity_id, details)
           VALUES (NULL, 'login_failed', 'users', $1,
                   jsonb_build_object('threshold', $2::int))`,
            [user.id, LOCKOUT_THRESHOLD],
          )
          .catch(() => undefined);
      });
      throw new UnauthorizedException({
        code: 'invalid_credentials',
        message: 'Invalid credentials.',
      });
    }

    // A good password clears the counter and the lock.
    await this.db.asSystemWrite(async (c) => {
      await c.query(
        `UPDATE users SET failed_logins = 0, locked_until = NULL,
                          last_login_at = now()
          WHERE id = $1`,
        [user.id],
      );
      await c
        .query(
          `INSERT INTO audit_logs (actor_user_id, action, entity, entity_id, details)
         VALUES ($1, 'login_succeeded', 'users', $1, '{}'::jsonb)`,
          [user.id],
        )
        .catch(() => undefined);
    });

    return this.buildAuthResult(
      {
        id: user.id,
        role: user.role,
        orgUnitId: user.org_unit_id,
      },
      user.must_change_password,
    );
  }

  // -------------------------------------------------- forced first change (6.2)
  /**
   * Sets a password the owner chose, clearing `must_change_password`.
   *
   * The current password is required even though the caller already holds a
   * token: the token exists to prove the account was reachable, the password is
   * what stops someone who merely found a browser left signed in from taking
   * the account over. Fine to require here — the one caller is the person who
   * just typed the bootstrap password.
   */
  async changePassword(
    userId: string,
    currentPassword: string,
    newPassword: string,
  ): Promise<{ changed: true; revokedOtherSessions: number }> {
    const row = await this.db.asSystem(async (c) => {
      const res = await c.query<{
        password_hash: string | null;
        is_active: boolean;
      }>('SELECT password_hash, is_active FROM users WHERE id = $1', [userId]);
      return res.rows[0];
    });
    if (!row?.is_active || !row.password_hash) {
      throw new UnauthorizedException({
        code: 'invalid_credentials',
        message: 'Invalid credentials.',
      });
    }

    const ok = await bcrypt.compare(currentPassword, row.password_hash);
    if (!ok) {
      throw new UnauthorizedException({
        code: 'invalid_credentials',
        message: 'The current password is not correct.',
      });
    }
    if (newPassword === currentPassword) {
      throw new BadRequestException({
        code: 'password_unchanged',
        message: 'Choose a password different from the one you were given.',
      });
    }

    const hash = await bcrypt.hash(newPassword, 10);
    // One transaction: the password, the flag, and the revocation of every other
    // session. A password rotation that leaves an old refresh token alive has
    // rotated nothing where it matters — the device that was stolen stays in.
    const revoked = await this.db.asSystemWrite(async (c) => {
      await c.query(
        `UPDATE users
            SET password_hash = $2,
                must_change_password = false,
                password_changed_at = now(),
                failed_logins = 0,
                locked_until = NULL,
                updated_at = now()
          WHERE id = $1`,
        [userId, hash],
      );
      const res = await c.query(
        'UPDATE refresh_tokens SET revoked_at = now() WHERE user_id = $1 AND revoked_at IS NULL',
        [userId],
      );
      await c
        .query(
          `INSERT INTO audit_logs (actor_user_id, action, entity, entity_id, details)
           VALUES ($1, 'password_changed', 'users', $1, '{}'::jsonb)`,
          [userId],
        )
        .catch(() => undefined);
      return res.rowCount ?? 0;
    });

    return { changed: true, revokedOtherSessions: revoked };
  }

  // ---------------------------------------------------------------- tokens
  async issueTokens(
    user: RequestUser,
    mustChangePassword = false,
  ): Promise<TokenPair> {
    const accessToken = await this.jwt.signAsync(
      {
        sub: user.id,
        role: user.role,
        unitId: user.orgUnitId,
        // Signed, not a client hint: the guard refuses every other route while
        // this is true (Phase 6.2).
        pwd: mustChangePassword,
      },
      {
        secret: process.env.JWT_SECRET ?? 'dev-jwt-secret-change-me',
        expiresIn: process.env.JWT_EXPIRES_IN ?? '15m',
      },
    );

    const refreshToken = generateRefreshToken();
    await this.db.asSystemWrite((c) =>
      c.query(
        `INSERT INTO refresh_tokens (user_id, token_hash, expires_at)
         VALUES ($1, $2, now() + ($3 || ' days')::interval)`,
        [user.id, sha256(refreshToken), String(REFRESH_TTL_DAYS)],
      ),
    );

    return {
      accessToken,
      refreshToken,
      expiresIn: 15 * 60,
    };
  }

  async refresh(refreshToken: string): Promise<TokenPair> {
    const row = await this.db.asSystem(async (c) => {
      const res = await c.query<{
        id: string;
        user_id: string;
        role: string;
        org_unit_id: string | null;
        is_active: boolean;
      }>(
        `SELECT rt.id, rt.user_id, u.role, u.org_unit_id, u.is_active
           FROM refresh_tokens rt
           JOIN users u ON u.id = rt.user_id
          WHERE rt.token_hash = $1
            AND rt.revoked_at IS NULL
            AND rt.expires_at > now()`,
        [sha256(refreshToken)],
      );
      return res.rows[0];
    });
    if (!row || !row.is_active)
      throw new UnauthorizedException({
        code: 'session_expired',
        message: 'Invalid refresh token.',
      });

    // rotate: the old token is single-use
    await this.db.asSystemWrite((c) =>
      c.query('UPDATE refresh_tokens SET revoked_at = now() WHERE id = $1', [
        row.id,
      ]),
    );
    return this.issueTokens({
      id: row.user_id,
      role: row.role,
      orgUnitId: row.org_unit_id,
    });
  }

  async logout(refreshToken: string): Promise<void> {
    await this.db.asSystemWrite((c) =>
      c.query(
        'UPDATE refresh_tokens SET revoked_at = now() WHERE token_hash = $1 AND revoked_at IS NULL',
        [sha256(refreshToken)],
      ),
    );
  }

  /** Tokens plus the freshly-read profile, so the client needs no second call. */
  private async buildAuthResult(
    user: RequestUser,
    mustChangePassword = false,
  ): Promise<AuthResult> {
    const tokens = await this.issueTokens(user, mustChangePassword);
    const profile = await this.db.asUser(user.id, async (c) => {
      const res = await c.query<SessionUser>(
        `SELECT id, name, phone, email, role, org_unit_id AS "orgUnitId",
                must_change_password AS "mustChangePassword"
           FROM users WHERE id = $1`,
        [user.id],
      );
      return res.rows[0];
    });
    return {
      ...tokens,
      mustChangePassword,
      user: profile ?? {
        id: user.id,
        name: '',
        phone: null,
        email: null,
        role: user.role,
        orgUnitId: user.orgUnitId ?? null,
        mustChangePassword,
      },
    };
  }

  /** Re-issue a session after a password change, now unrestricted. */
  async sessionAfterPasswordChange(userId: string): Promise<AuthResult> {
    const user = await this.loadUser(userId);
    if (!user) {
      throw new UnauthorizedException({
        code: 'session_expired',
        message: 'Account is not active.',
      });
    }
    return this.buildAuthResult(user, false);
  }

  // ---------------------------------------------------------------- helpers
  private async findActiveUserByPhone(
    phone: string,
  ): Promise<RequestUser | null> {
    const u = await this.db.asSystem(async (c) => {
      const res = await c.query<{
        id: string;
        role: string;
        org_unit_id: string | null;
      }>(
        'SELECT id, role, org_unit_id FROM users WHERE phone = $1 AND is_active',
        [phone],
      );
      return res.rows[0];
    });
    return u ? { id: u.id, role: u.role, orgUnitId: u.org_unit_id } : null;
  }

  /** Used by the DB context guard to load fresh role/unit on every request. */
  async loadUser(userId: string): Promise<RequestUser | null> {
    // Identity is known here, so this runs as the user; RLS lets anyone read
    // their own row, and (for Admins) everything.
    const u = await this.db.asUser(userId, async (c) => {
      const res = await c.query<{
        id: string;
        name: string;
        phone: string | null;
        email: string | null;
        role: string;
        org_unit_id: string | null;
      }>(
        'SELECT id, name, phone, email, role, org_unit_id FROM users WHERE id = $1 AND is_active',
        [userId],
      );
      return res.rows[0];
    });
    if (!u) return null;
    return {
      id: u.id,
      name: u.name,
      phone: u.phone,
      email: u.email,
      role: u.role,
      orgUnitId: u.org_unit_id,
    };
  }

  /** Password change for admins; refuses weak passwords. */
  async setPassword(
    actorId: string,
    userId: string,
    password: string,
  ): Promise<void> {
    if (password.length < 12) {
      throw new BadRequestException({
        code: 'name_too_short',
        message: 'Password must be at least 12 characters.',
      });
    }
    const hash = await bcrypt.hash(password, 12);
    await this.db.asUser(actorId, (c) =>
      c.query('UPDATE users SET password_hash = $1 WHERE id = $2', [
        hash,
        userId,
      ]),
    );
  }
}

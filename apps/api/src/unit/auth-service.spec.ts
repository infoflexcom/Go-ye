/**
 * AuthService business rules, with a scripted database.
 *
 * The interesting decisions are not the SQL — the hierarchy suite proves those
 * against real Postgres — but the rules around it: a code is single use, an
 * expired or over-attempted code is refused, unknown numbers and wrong
 * passwords look identical, and a refresh token is rotated exactly once.
 */
import { UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcryptjs';
import { AuthService } from '../auth/auth.service';
import { SmsProvider } from '../auth/sms.provider';
import { sha256 } from '../auth/auth.tokens';

// ---------------------------------------------------------------- fakes

interface Query {
  sql: string;
  params: unknown[];
}

class FakeTx {
  constructor(private readonly script: Script) {}

  async query<T = any>(
    sql: string,
    params: unknown[] = [],
  ): Promise<{ rows: T[] }> {
    this.script.queries.push({ sql: sql.replace(/\s+/g, ' ').trim(), params });
    return { rows: this.script.answer(sql, params) as T[] };
  }
}

type Handler = (sql: string, params: unknown[]) => unknown[];

class Script {
  queries: Query[] = [];
  private handlers: Array<[RegExp, Handler]> = [];

  when(pattern: RegExp, handler: Handler): this {
    this.handlers.push([pattern, handler]);
    return this;
  }

  answer(sql: string, params: unknown[]): unknown[] {
    for (const [pattern, handler] of this.handlers) {
      if (pattern.test(sql)) return handler(sql, params);
    }
    return [];
  }

  get db(): any {
    const run = (fn: (tx: FakeTx) => Promise<any>) => fn(new FakeTx(this));
    return {
      asSystem: run,
      asSystemWrite: run,
      asUser: (_id: string, fn: (tx: FakeTx) => Promise<any>) => run(fn),
    };
  }

  find(pattern: RegExp): Query | undefined {
    return this.queries.find((q) => pattern.test(q.sql));
  }

  count(pattern: RegExp): number {
    return this.queries.filter((q) => pattern.test(q.sql)).length;
  }
}

class RecordingSms implements SmsProvider {
  sent: Array<{ to: string; message: string }> = [];

  async send(to: string, message: string): Promise<void> {
    this.sent.push({ to, message });
  }

  clear(): void {
    this.sent = [];
  }

  lastCodeFor(phone: string): string | undefined {
    const match = this.sent
      .filter((s) => s.to === phone)
      .pop()
      ?.message.match(/\b(\d{6})\b/);
    return match?.[1];
  }
}

const USER_ID = '11111111-1111-4111-8111-111111111111';
const PHONE = '+2348012345678';

function build() {
  const script = new Script();
  const sms = new RecordingSms();
  const jwt = {
    signAsync: jest.fn().mockResolvedValue('signed.access.token'),
  } as unknown as JwtService;
  const service = new AuthService(script.db, jwt, sms);
  return { script, sms, service };
}

// ---------------------------------------------------------------- tests

describe('AuthService.requestOtp', () => {
  it('sends a code to a known, active number', async () => {
    const { script, sms, service } = build();
    script
      .when(/INSERT INTO otp_codes/, () => [])
      .when(/SELECT EXISTS/, () => [{ exists: true }]);

    const result = await service.requestOtp('08012345678');

    expect(result).toEqual({ sent: true, expiresInSeconds: 600 });
    expect(sms.sent).toHaveLength(1);
    expect(sms.sent[0].to).toBe('+08012345678');
    expect(sms.lastCodeFor('+08012345678')).toMatch(/^\d{6}$/);
  });

  it('always reports success even for an unknown number (no account enumeration)', async () => {
    const { script, sms, service } = build();
    script
      .when(/INSERT INTO otp_codes/, () => [])
      .when(/SELECT EXISTS/, () => [{ exists: false }]);

    await expect(service.requestOtp('+2349999999999')).resolves.toEqual({
      sent: true,
      expiresInSeconds: 600,
    });
    expect(sms.sent).toHaveLength(0);
  });

  it('stores only the hash of the code, never the code', async () => {
    const { script, sms, service } = build();
    script
      .when(/INSERT INTO otp_codes/, () => [])
      .when(/SELECT EXISTS/, () => [{ exists: true }]);

    await service.requestOtp(PHONE);
    const code = sms.lastCodeFor(PHONE)!;
    const insert = script.find(/INSERT INTO otp_codes/)!;

    expect(insert.params).toContain(sha256(code));
    expect(insert.params).not.toContain(code);
    expect(insert.sql).toContain('WHERE EXISTS');
  });
});

describe('AuthService.verifyOtp', () => {
  const challenge = (over: Record<string, unknown> = {}) => [
    {
      id: 'c1',
      code_hash: sha256('123456'),
      attempts: 0,
      expired: false,
      ...over,
    },
  ];

  it('accepts a correct code, consumes it, and returns tokens + profile', async () => {
    const { script, service } = build();
    script
      .when(/FROM otp_codes/, () => challenge())
      .when(/UPDATE otp_codes SET consumed_at/, () => [])
      .when(/SELECT id, role, org_unit_id FROM users WHERE phone/, () => [
        { id: USER_ID, role: 'PARISH_PASTOR_ADMIN', org_unit_id: 'u-1' },
      ])
      .when(/INSERT INTO refresh_tokens/, () => [])
      .when(/SELECT id, name, phone, email, role/, () => [
        {
          id: USER_ID,
          name: 'Grace Leader',
          phone: PHONE,
          email: null,
          role: 'PARISH_PASTOR_ADMIN',
          orgUnitId: 'u-1',
        },
      ]);

    const result = await service.verifyOtp(PHONE, '123456');

    expect(result.accessToken).toBe('signed.access.token');
    expect(result.expiresIn).toBe(900);
    expect(result.user).toMatchObject({
      id: USER_ID,
      role: 'PARISH_PASTOR_ADMIN',
    });
    expect(script.count(/consumed_at = now\(\)/)).toBe(1);
  });

  it('refuses when no code was requested', async () => {
    const { script, service } = build();
    script.when(/FROM otp_codes/, () => []);
    await expect(service.verifyOtp(PHONE, '123456')).rejects.toThrow(
      /Request a code/,
    );
  });

  it('refuses an expired code', async () => {
    const { script, service } = build();
    script.when(/FROM otp_codes/, () => challenge({ expired: true }));
    await expect(service.verifyOtp(PHONE, '123456')).rejects.toThrow(
      /Code expired/,
    );
  });

  it('refuses once the attempt limit is reached', async () => {
    const { script, service } = build();
    script.when(/FROM otp_codes/, () => challenge({ attempts: 5 }));
    await expect(service.verifyOtp(PHONE, '123456')).rejects.toThrow(
      /Too many attempts/,
    );
  });

  it('counts a wrong code and does not consume the challenge', async () => {
    const { script, service } = build();
    script
      .when(/FROM otp_codes/, () => challenge())
      .when(/UPDATE otp_codes SET attempts/, () => []);

    await expect(service.verifyOtp(PHONE, '999999')).rejects.toThrow(
      UnauthorizedException,
    );
    expect(script.count(/attempts = attempts \+ 1/)).toBe(1);
    expect(script.count(/consumed_at = now\(\)/)).toBe(0);
  });

  it('a correct code is refused if the account was deactivated meanwhile', async () => {
    const { script, service } = build();
    script
      .when(/FROM otp_codes/, () => challenge())
      .when(/UPDATE otp_codes SET consumed_at/, () => [])
      .when(/SELECT id, role, org_unit_id FROM users WHERE phone/, () => []);

    await expect(service.verifyOtp(PHONE, '123456')).rejects.toThrow(
      /No account/,
    );
  });
});

describe('AuthService.loginWithPassword', () => {
  const hash = bcrypt.hashSync('GoYeAdminPass2026', 10);

  const withUser = (over: Record<string, unknown> = {}) =>
    build().script.when(/FROM users WHERE lower\(email\)/, () => [
      {
        id: USER_ID,
        role: 'ADMIN',
        org_unit_id: null,
        password_hash: hash,
        is_active: true,
        ...over,
      },
    ]);

  it('returns tokens for the right password', async () => {
    const script = withUser();
    script
      .when(/INSERT INTO refresh_tokens/, () => [])
      .when(/SELECT id, name, phone, email, role/, () => [
        {
          id: USER_ID,
          name: 'Admin',
          phone: null,
          email: 'admin@goye.test',
          role: 'ADMIN',
          orgUnitId: null,
        },
      ]);
    const service = new AuthService(
      script.db,
      { signAsync: jest.fn().mockResolvedValue('a.t') } as any,
      new RecordingSms(),
    );

    await expect(
      service.loginWithPassword('admin@goye.test', 'GoYeAdminPass2026'),
    ).resolves.toMatchObject({
      accessToken: 'a.t',
    });
  });

  it('uses the same error for a wrong password and an unknown email', async () => {
    const wrong = withUser();
    const service1 = new AuthService(wrong.db, {} as any, new RecordingSms());
    await expect(
      service1.loginWithPassword('admin@goye.test', 'nope'),
    ).rejects.toThrow('Invalid credentials.');

    const missing = build().script.when(
      /FROM users WHERE lower\(email\)/,
      () => [],
    );
    const service2 = new AuthService(missing.db, {} as any, new RecordingSms());
    await expect(
      service2.loginWithPassword('ghost@goye.test', 'nope'),
    ).rejects.toThrow('Invalid credentials.');
  });

  it('refuses a deactivated account and an account without a password', async () => {
    for (const over of [{ is_active: false }, { password_hash: null }]) {
      const script = withUser(over);
      const service = new AuthService(script.db, {} as any, new RecordingSms());
      await expect(
        service.loginWithPassword('admin@goye.test', 'GoYeAdminPass2026'),
      ).rejects.toThrow('Invalid credentials.');
    }
  });
});

describe('AuthService.refresh + logout', () => {
  it('rotates: the presented token is revoked and a new pair is issued', async () => {
    const { script, service } = build();
    script
      .when(/FROM refresh_tokens/, () => [
        {
          id: 'r1',
          user_id: USER_ID,
          role: 'ADMIN',
          org_unit_id: null,
          is_active: true,
        },
      ])
      .when(/UPDATE refresh_tokens SET revoked_at/, () => [])
      .when(/INSERT INTO refresh_tokens/, () => [])
      .when(/SELECT id, name, phone, email, role/, () => [
        {
          id: USER_ID,
          name: 'Admin',
          phone: null,
          email: null,
          role: 'ADMIN',
          orgUnitId: null,
        },
      ]);

    const tokens = await service.refresh('stale-token');
    expect(tokens.refreshToken).not.toBe('stale-token');
    expect(script.count(/revoked_at = now\(\) WHERE id/)).toBe(1);
    // the lookup is by hash, so the raw token is never in the database
    expect(script.find(/FROM refresh_tokens/)!.params).toEqual([
      sha256('stale-token'),
    ]);
  });

  it('refuses an unknown or expired refresh token', async () => {
    const { script, service } = build();
    script.when(/FROM refresh_tokens/, () => []);
    await expect(service.refresh('nope')).rejects.toThrow(
      /Invalid refresh token/,
    );
  });

  it('refuses a refresh token belonging to a deactivated user', async () => {
    const { script, service } = build();
    script.when(/FROM refresh_tokens/, () => [
      {
        id: 'r1',
        user_id: USER_ID,
        role: 'ADMIN',
        org_unit_id: null,
        is_active: false,
      },
    ]);
    await expect(service.refresh('t')).rejects.toThrow(/Invalid refresh token/);
  });

  it('logout revokes by hash and is silent when the token is already gone', async () => {
    const { script, service } = build();
    script.when(/UPDATE refresh_tokens SET revoked_at/, () => []);
    await expect(service.logout('abc')).resolves.toBeUndefined();
    expect(script.find(/UPDATE refresh_tokens/)!.params).toEqual([
      sha256('abc'),
    ]);
  });
});

describe('AuthService.setPassword', () => {
  it('refuses a weak password before touching the database', async () => {
    const { script, service } = build();
    await expect(
      service.setPassword(USER_ID, USER_ID, 'short'),
    ).rejects.toThrow(/at least 12/);
    expect(script.queries).toHaveLength(0);
  });

  it('stores a bcrypt hash, never the password', async () => {
    const { script, service } = build();
    script.when(/UPDATE users SET password_hash/, () => []);
    const password = 'CorrectHorseBatteryStaple';

    await service.setPassword(USER_ID, USER_ID, password);

    const update = script.find(/UPDATE users SET password_hash/)!;
    expect(update.params[0]).not.toBe(password);
    expect(await bcrypt.compare(password, update.params[0] as string)).toBe(
      true,
    );
  });
});

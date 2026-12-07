/**
 * Unit tests for the business rules that keep the hierarchy honest.
 *
 * These run with no database and no HTTP: guards, token handling, the error
 * translation table, and the scope decisions are pure functions of their inputs.
 * The database-backed proofs live in test/hierarchy/hierarchy.e2e-spec.ts.
 */
import {
  ExecutionContext,
  ForbiddenException,
  HttpStatus,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { DbService, RequestUser } from '../db/db.service';
import {
  JwtAuthGuard,
  PUBLIC_KEY,
  ROLES_KEY,
  RolesGuard,
  UnitScopeGuard,
} from '../auth/guards';
import { callerOf } from '../auth/authed-request';
import {
  generateOtp,
  generateRefreshToken,
  hashMatches,
  normalizePhone,
  sha256,
} from '../auth/auth.tokens';
import { DatabaseErrorFilter } from '../common/errors';

// ---------------------------------------------------------------- test doubles

function contextFor(user?: RequestUser, headers: Record<string, string> = {}) {
  const req: any = { headers, user };
  return {
    switchToHttp: () => ({ getRequest: () => req }),
    getHandler: () => undefined,
    getClass: () => undefined,
  } as unknown as ExecutionContext;
}

function reflectorReturning(values: Record<string, unknown>) {
  return {
    getAllAndOverride: (key: string) => values[key],
  } as unknown as Reflector;
}

const PARISH_USER: RequestUser = {
  id: '11111111-1111-4111-8111-111111111111',
  role: 'PARISH_PASTOR_ADMIN',
  orgUnitId: '22222222-2222-4222-8222-222222222222',
};
const ADMIN: RequestUser = {
  id: '33333333-3333-4333-8333-333333333333',
  role: 'ADMIN',
  orgUnitId: null,
};

function responseSpy() {
  const res: any = {
    statusCode: 0,
    body: undefined,
    status(code: number) {
      res.statusCode = code;
      return res;
    },
    json(body: unknown) {
      res.body = body;
      return res;
    },
  };
  return res;
}

function hostFor(res: any) {
  return { switchToHttp: () => ({ getResponse: () => res }) } as any;
}

// ---------------------------------------------------------------- phone + OTP

describe('phone normalisation (every level logs in by number)', () => {
  it('accepts the ways a Nigerian number is actually written', () => {
    const expected = '+2348012345678';
    expect(normalizePhone('+2348012345678')).toBe(expected);
    expect(normalizePhone('2348012345678')).toBe(expected);
    expect(normalizePhone('+234 801 234 5678')).toBe(expected);
    expect(normalizePhone('08012345678')).toBe('+08012345678');
  });

  it('strips punctuation but keeps exactly one leading plus', () => {
    expect(normalizePhone('++234(801)234-5678')).toBe('++2348012345678');
    expect(normalizePhone('234-801-234-5678')).toBe('+2348012345678');
  });
});

describe('OTP handling', () => {
  it('generates a 6 digit code', () => {
    for (let i = 0; i < 50; i++) expect(generateOtp()).toMatch(/^\d{6}$/);
  });

  it('does not repeat itself in practice', () => {
    const codes = new Set(Array.from({ length: 200 }, () => generateOtp()));
    expect(codes.size).toBeGreaterThan(150);
  });

  it('hashes with the pepper and verifies with a timing-safe compare', () => {
    const stored = sha256('123456');
    expect(stored).toHaveLength(64);
    expect(hashMatches(stored, '123456')).toBe(true);
    expect(hashMatches(stored, '123457')).toBe(false);
    expect(hashMatches(stored, '')).toBe(false);
  });

  it('never stores the plaintext code', () => {
    expect(sha256('123456')).not.toContain('123456');
  });

  it('issues long, url-safe refresh tokens', () => {
    const token = generateRefreshToken();
    expect(token.length).toBeGreaterThanOrEqual(60);
    expect(token).toMatch(/^[A-Za-z0-9_-]+$/);
    expect(generateRefreshToken()).not.toBe(token);
  });
});

// ---------------------------------------------------------------- caller

describe('callerOf', () => {
  it('returns the authenticated user', () => {
    const req = { user: PARISH_USER } as any;
    expect(callerOf(req)).toBe(PARISH_USER);
  });

  it('refuses a request that never passed the auth guard', () => {
    expect(() => callerOf({} as any)).toThrow(UnauthorizedException);
  });
});

// ---------------------------------------------------------------- role gate

describe('RolesGuard', () => {
  const guard = (roles?: string[]) =>
    new RolesGuard(reflectorReturning(roles ? { [ROLES_KEY]: roles } : {}));

  it('lets everyone through a route with no role requirement', () => {
    expect(guard().canActivate(contextFor(PARISH_USER))).toBe(true);
  });

  it('Admin passes every role gate it is not excluded from', () => {
    expect(guard(['PARISH_PASTOR_ADMIN']).canActivate(contextFor(ADMIN))).toBe(
      true,
    );
  });

  it('a parish leader cannot reach an Admin-only route', () => {
    expect(() => guard(['ADMIN']).canActivate(contextFor(PARISH_USER))).toThrow(
      ForbiddenException,
    );
  });

  it('a matching role passes', () => {
    expect(
      guard(['PARISH_PASTOR_ADMIN', 'SOUL_WINNER']).canActivate(
        contextFor(PARISH_USER),
      ),
    ).toBe(true);
  });

  it('an unauthenticated request to a protected route is 401, not 403', () => {
    expect(() => guard(['ADMIN']).canActivate(contextFor(undefined))).toThrow(
      UnauthorizedException,
    );
  });

  it('ADMIN_ONLY_SELF keeps Admin out of self-scoped routes', () => {
    // Reserved for routes an Admin must not use on behalf of a leader.
    expect(() =>
      guard(['PARISH_PASTOR_ADMIN', 'ADMIN_ONLY_SELF']).canActivate(
        contextFor(ADMIN),
      ),
    ).toThrow(ForbiddenException);
  });
});

// ---------------------------------------------------------------- unit scope

describe('UnitScopeGuard', () => {
  const guard = () => new UnitScopeGuard({} as unknown as DbService);

  it('public routes pass without a user', async () => {
    await expect(guard().canActivate(contextFor(undefined))).resolves.toBe(
      true,
    );
  });

  it('a leader without a unit is refused (they could see nothing)', async () => {
    await expect(
      guard().canActivate(contextFor({ ...PARISH_USER, orgUnitId: null })),
    ).rejects.toThrow(ForbiddenException);
  });

  it('Admin has no unit and is still allowed', async () => {
    await expect(guard().canActivate(contextFor(ADMIN))).resolves.toBe(true);
  });

  it('a leader with a unit is allowed; RLS narrows the rows', async () => {
    await expect(guard().canActivate(contextFor(PARISH_USER))).resolves.toBe(
      true,
    );
  });
});

// ------------------------------------------------------- database error table

describe('DatabaseErrorFilter (Postgres -> HTTP)', () => {
  const filter = new DatabaseErrorFilter();
  const apply = (exception: any) => {
    const res = responseSpy();
    filter.catch(exception, hostFor(res));
    return res;
  };

  it('RLS denial (42501) is 403, never 500', () => {
    // Raising this is how Postgres refuses a write outside the caller's subtree.
    const res = apply({
      code: '42501',
      message: 'new row violates row-level security policy',
    });
    expect(res.statusCode).toBe(HttpStatus.FORBIDDEN);
    expect(res.body.message).toMatch(/outside your scope/i);
  });

  it('duplicate key (23505) is 409 with the detail', () => {
    const res = apply({
      code: '23505',
      detail: 'Key (phone)=(+2348012) already exists.',
    });
    expect(res.statusCode).toBe(HttpStatus.CONFLICT);
    expect(res.body.detail).toContain('already exists');
  });

  it('missing parent unit (23503) is 400', () => {
    const res = apply({
      code: '23503',
      detail: 'parent_id not present in org_units',
    });
    expect(res.statusCode).toBe(HttpStatus.BAD_REQUEST);
  });

  it('a hierarchy check violation (23514) surfaces its message', () => {
    const res = apply({
      code: '23514',
      message: 'parent level must be exactly one above child level',
    });
    expect(res.statusCode).toBe(HttpStatus.BAD_REQUEST);
    expect(res.body.message).toMatch(/one above/);
  });

  it('a NOT NULL violation (23502) names the column', () => {
    const res = apply({ code: '23502', column: 'full_name' });
    expect(res.statusCode).toBe(HttpStatus.BAD_REQUEST);
    expect(res.body.message).toContain('full_name');
  });

  it('passes HttpExceptions through unchanged', () => {
    const res = apply(new ForbiddenException('Outside your unit scope.'));
    expect(res.statusCode).toBe(HttpStatus.FORBIDDEN);
    expect(res.body.message).toBe('Outside your unit scope.');
    expect(res.body.statusCode).toBe(HttpStatus.FORBIDDEN);
  });

  it('an unrecognised failure is 500 without leaking internals', () => {
    const res = apply({ code: 'XX000', message: 'secret internal detail' });
    expect(res.statusCode).toBe(HttpStatus.INTERNAL_SERVER_ERROR);
    expect(res.body.message).toBe('Internal server error');
  });
});

describe('JwtAuthGuard', () => {
  const build = async (opts: {
    isPublic?: boolean;
    token?: string;
    verified?: { sub: string } | Error;
    user?: RequestUser | null;
  }) => {
    const auth = {
      loadUser: jest.fn().mockResolvedValue(opts.user ?? null),
    };
    const jwt = {
      verifyAsync: jest.fn(() => {
        if (opts.verified instanceof Error)
          return Promise.reject(opts.verified);
        return Promise.resolve(opts.verified ?? { sub: 'x' });
      }),
    };
    const guard = new JwtAuthGuard(
      reflectorReturning(opts.isPublic ? { [PUBLIC_KEY]: true } : {}),
      jwt as unknown as JwtService,
      auth as any,
    );
    return { guard, auth, jwt };
  };

  it('lets @Public routes through without looking at the header', async () => {
    const { guard, jwt } = await build({ isPublic: true });
    await expect(guard.canActivate(contextFor(undefined, {}))).resolves.toBe(
      true,
    );
    expect(jwt.verifyAsync).not.toHaveBeenCalled();
  });

  it('rejects a missing header', async () => {
    const { guard } = await build({});
    await expect(guard.canActivate(contextFor(undefined, {}))).rejects.toThrow(
      UnauthorizedException,
    );
  });

  it('rejects a non-bearer scheme', async () => {
    const { guard } = await build({});
    await expect(
      guard.canActivate(contextFor(undefined, { authorization: 'Basic abc' })),
    ).rejects.toThrow(UnauthorizedException);
  });

  it('rejects a token that does not verify', async () => {
    const { guard } = await build({ verified: new Error('jwt expired') });
    await expect(
      guard.canActivate(contextFor(undefined, { authorization: 'Bearer abc' })),
    ).rejects.toThrow(/Invalid or expired/);
  });

  it('rejects a valid token for a deactivated account', async () => {
    const { guard } = await build({ verified: { sub: 'x' }, user: null });
    await expect(
      guard.canActivate(contextFor(undefined, { authorization: 'Bearer abc' })),
    ).rejects.toThrow(/not active/);
  });

  it('re-reads the user from the database rather than trusting the token', async () => {
    const { guard, auth } = await build({
      verified: { sub: 'u1' },
      user: PARISH_USER,
    });
    const ctx = contextFor(undefined, { authorization: 'Bearer abc' });
    await expect(guard.canActivate(ctx)).resolves.toBe(true);
    expect(auth.loadUser).toHaveBeenCalledWith('u1');
    expect((ctx.switchToHttp().getRequest() as any).user).toBe(PARISH_USER);
  });
});

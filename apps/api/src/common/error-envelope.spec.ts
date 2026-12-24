import { HttpException, HttpStatus } from '@nestjs/common';
import { ArgumentsHost } from '@nestjs/common';
import { DatabaseErrorFilter, codeForStatus } from './errors';
import { codeForConstraint, ERROR_CODES } from './error-codes';

/**
 * Phase 4.5 — the error envelope.
 *
 * The code is the contract the Flutter app translates against, so these tests
 * assert the two properties that matter: every failure leaves with a code from
 * the catalogue, and a handler that named one keeps it rather than being
 * overwritten by the status-based guess.
 */

function hostFor(): {
  host: ArgumentsHost;
  body: () => any;
  status: () => number;
} {
  let sent: any;
  let code = 0;
  const response = {
    status(s: number) {
      code = s;
      return response;
    },
    json(b: any) {
      sent = b;
      return response;
    },
  };
  const host = {
    switchToHttp: () => ({ getResponse: () => response }),
  } as unknown as ArgumentsHost;
  return { host, body: () => sent, status: () => code };
}

describe('the error catalogue', () => {
  it('has no duplicate codes', () => {
    expect(new Set(ERROR_CODES).size).toBe(ERROR_CODES.length);
  });

  it('only uses lower_snake_case names, which the Dart client parses', () => {
    for (const code of ERROR_CODES) {
      expect(code).toMatch(/^[a-z]+(_[a-z]+)*$/);
    }
  });
});

describe('codeForConstraint', () => {
  it('maps the constraints the DTOs actually use', () => {
    expect(codeForConstraint('isNotEmpty')).toBe('field_required');
    expect(codeForConstraint('isString')).toBe('field_required');
    expect(codeForConstraint('minLength')).toBe('name_too_short');
    expect(codeForConstraint('matches')).toBe('invalid_phone');
    expect(codeForConstraint('isEmail')).toBe('invalid_email');
    expect(codeForConstraint('isUuid')).toBe('invalid_uuid');
    expect(codeForConstraint('isIn')).toBe('validation_failed');
  });

  it('falls back rather than throwing on a constraint added later', () => {
    // A rule added to a DTO must not 500 the request that trips it.
    expect(codeForConstraint('someFutureRule')).toBe('validation_failed');
    expect(ERROR_CODES).toContain(codeForConstraint('someFutureRule'));
  });
});

describe('codeForStatus', () => {
  it('names the obvious statuses', () => {
    expect(codeForStatus(400)).toBe('validation_failed');
    expect(codeForStatus(401)).toBe('session_expired');
    expect(codeForStatus(403)).toBe('role_not_allowed');
    expect(codeForStatus(404)).toBe('not_found');
    expect(codeForStatus(409)).toBe('duplicate_value');
    expect(codeForStatus(429)).toBe('cap_reached');
    expect(codeForStatus(503)).toBe('database_unavailable');
  });

  it('treats every 5xx as internal_error and anything else as validation', () => {
    expect(codeForStatus(500)).toBe('internal_error');
    expect(codeForStatus(502)).toBe('internal_error');
    expect(codeForStatus(418)).toBe('validation_failed');
  });
});

describe('DatabaseErrorFilter', () => {
  const filter = new DatabaseErrorFilter();

  it('keeps the code a handler named explicitly', () => {
    // The auth handlers name `invalid_credentials`; a 401 would otherwise become
    // the generic `session_expired`, and the app would tell somebody with a typo
    // that their session had ended.
    const { host, body, status } = hostFor();
    filter.catch(
      new HttpException(
        { code: 'invalid_credentials', message: 'Invalid credentials.' },
        HttpStatus.UNAUTHORIZED,
      ),
      host,
    );
    expect(status()).toBe(401);
    expect(body().code).toBe('invalid_credentials');
    expect(body().message).toBe('Invalid credentials.');
  });

  it('stamps a code on a plain string exception', () => {
    const { host, body, status } = hostFor();
    filter.catch(new HttpException('Nope', HttpStatus.NOT_FOUND), host);
    expect(status()).toBe(404);
    expect(body().code).toBe('not_found');
    expect(body().message).toBe('Nope');
  });

  it('carries a validation failure’s field map through untouched', () => {
    const { host, body } = hostFor();
    filter.catch(
      new HttpException(
        {
          code: 'validation_failed',
          message: 'One or more fields are invalid.',
          fields: { phone: 'invalid_phone' },
        },
        HttpStatus.BAD_REQUEST,
      ),
      host,
    );
    expect(body().code).toBe('validation_failed');
    expect(body().fields).toEqual({ phone: 'invalid_phone' });
  });

  it('turns an RLS denial into 403 outside_scope, not a 500', () => {
    const { host, body, status } = hostFor();
    filter.catch(
      { code: '42501', message: 'new row violates row-level security' },
      host,
    );
    expect(status()).toBe(403);
    expect(body().code).toBe('outside_scope');
  });

  it('maps the other Postgres SQLSTATEs it knows', () => {
    const cases: Array<[string, number, string]> = [
      ['23505', 409, 'duplicate_value'],
      ['23503', 400, 'not_found'],
      ['23502', 400, 'field_required'],
    ];
    for (const [sqlstate, expectedStatus, expectedCode] of cases) {
      const { host, body, status } = hostFor();
      filter.catch(
        { code: sqlstate, message: 'x', detail: 'd', column: 'phone' },
        host,
      );
      expect(status()).toBe(expectedStatus);
      expect(body().code).toBe(expectedCode);
    }
  });

  it('never leaks an internal error’s stack to the client', () => {
    const { host, body, status } = hostFor();
    filter.catch(
      new Error('connection string: postgres://user:secret@host'),
      host,
    );
    expect(status()).toBe(500);
    expect(body().code).toBe('internal_error');
    expect(JSON.stringify(body())).not.toContain('secret');
  });
});

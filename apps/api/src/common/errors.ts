import {
  ArgumentsHost,
  Catch,
  ExceptionFilter,
  ForbiddenException,
  HttpException,
  HttpStatus,
  Logger,
} from '@nestjs/common';
import { Response } from 'express';
import { ApiErrorBody, ErrorCode } from './error-codes';
import { reportError } from './crash-reporting';

/**
 * Converts PostgreSQL errors into honest HTTP responses.
 *
 * RLS denies writes by raising `new row violates row-level security policy`,
 * which arrives as SQLSTATE 42501. A client trying to create a convert outside
 * its subtree must see 403, not a 500.
 */
@Catch()
export class DatabaseErrorFilter implements ExceptionFilter {
  private readonly logger = new Logger(DatabaseErrorFilter.name);

  catch(exception: any, host: ArgumentsHost): void {
    const res = host.switchToHttp().getResponse<Response>();
    // `getRequest` is optional: the unit tests exercise this filter with a host
    // that has only a response, and a filter that throws while building its report
    // would turn every error into an empty socket. So the accessor is probed
    // before it is called.
    const http = host.switchToHttp();
    const req =
      (typeof http.getRequest === 'function'
        ? http.getRequest<{
            method?: string;
            // Express gives the *pattern* here (`/dashboards/unit/:id`), not the filled
            // URL — which is exactly what should reach Sentry.
            route?: { path?: string };
            baseUrl?: string;
            user?: { id: string; role: string };
            headers?: Record<string, unknown>;
          }>()
        : undefined) ?? undefined;

    /**
     * Phase 5.3: report the failures that are ours.
     *
     * The route pattern is used rather than `req.url` on purpose: a URL can carry
     * a record id, and Sentry is not a place to keep one. 4xx are the caller's
     * fault and are not errors, so only 5xx reaches the exception pipeline; the
     * few 4xx that indicate a real problem (a rejected sync write) report
     * themselves as warnings at their call site.
     */
    const route = `${req?.method ?? '?'} ${req?.baseUrl ?? ''}${req?.route?.path ?? ''}`;
    const scope = {
      route,
      user: req?.user ? { id: req.user.id, role: req.user.role } : null,
    };

    if (exception instanceof HttpException) {
      const status = exception.getStatus();
      const body = exception.getResponse();
      const payload =
        typeof body === 'string'
          ? { statusCode: status, message: body }
          : { statusCode: status, ...(body as object) };
      // Phase 4.5: every error leaves with a code the app can translate. A
      // handler that named one explicitly keeps it; otherwise the status is the
      // best available signal, which still beats showing English to a Yoruba
      // speaker.
      res.status(status).json({
        code: codeForStatus(status),
        ...payload,
      } as ApiErrorBody);
      return;
    }

    const code: string | undefined = exception?.code;
    if (code === '42501') {
      res.status(HttpStatus.FORBIDDEN).json({
        statusCode: HttpStatus.FORBIDDEN,
        error: 'Forbidden',
        code: 'outside_scope',
        message: 'This unit is outside your scope.',
      });
      return;
    }
    if (code === '23505') {
      res.status(HttpStatus.CONFLICT).json({
        statusCode: HttpStatus.CONFLICT,
        error: 'Conflict',
        code: 'duplicate_value',
        message: 'Duplicate value',
        detail: exception.detail,
      });
      return;
    }
    if (code === '23503') {
      res.status(HttpStatus.BAD_REQUEST).json({
        statusCode: HttpStatus.BAD_REQUEST,
        error: 'Bad Request',
        code: 'not_found',
        message: 'Referenced record does not exist',
        detail: exception.detail,
      });
      return;
    }
    // Hierarchy rules raise check_violation with a human message.
    if (code === '23514') {
      res.status(HttpStatus.BAD_REQUEST).json({
        statusCode: HttpStatus.BAD_REQUEST,
        error: 'Bad Request',
        code: 'validation_failed',
        message: exception.message,
      });
      return;
    }
    if (code === '23502') {
      res.status(HttpStatus.BAD_REQUEST).json({
        statusCode: HttpStatus.BAD_REQUEST,
        code: 'field_required',
        message: `Missing required field: ${exception.column}`,
      });
      return;
    }

    this.logger.error(exception?.message ?? exception, exception?.stack);
    reportError(exception, scope);
    res.status(HttpStatus.INTERNAL_SERVER_ERROR).json({
      statusCode: HttpStatus.INTERNAL_SERVER_ERROR,
      code: 'internal_error',
      message: 'Internal server error',
    });
  }
}

/**
 * The code for a status, when the handler did not name one. Coarse on purpose:
 * a 401 from anywhere means the session is not usable, and the app's sentence
 * for that is the same wherever it came from.
 */
export function codeForStatus(status: number): ErrorCode {
  switch (status) {
    case 400:
      return 'validation_failed';
    case 401:
      return 'session_expired';
    case 403:
      return 'role_not_allowed';
    case 404:
      return 'not_found';
    case 409:
      return 'duplicate_value';
    case 429:
      return 'cap_reached';
    case 503:
      return 'database_unavailable';
    default:
      return status >= 500 ? 'internal_error' : 'validation_failed';
  }
}

export function forbidden(message = 'Not allowed'): never {
  throw new ForbiddenException(message);
}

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

    if (exception instanceof HttpException) {
      const status = exception.getStatus();
      const body = exception.getResponse();
      res
        .status(status)
        .json(
          typeof body === 'string'
            ? { statusCode: status, message: body }
            : { statusCode: status, ...(body as object) },
        );
      return;
    }

    const code: string | undefined = exception?.code;
    if (code === '42501') {
      res.status(HttpStatus.FORBIDDEN).json({
        statusCode: HttpStatus.FORBIDDEN,
        error: 'Forbidden',
        message: 'This unit is outside your scope.',
      });
      return;
    }
    if (code === '23505') {
      res.status(HttpStatus.CONFLICT).json({
        statusCode: HttpStatus.CONFLICT,
        error: 'Conflict',
        message: 'Duplicate value',
        detail: exception.detail,
      });
      return;
    }
    if (code === '23503') {
      res.status(HttpStatus.BAD_REQUEST).json({
        statusCode: HttpStatus.BAD_REQUEST,
        error: 'Bad Request',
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
        message: exception.message,
      });
      return;
    }
    if (code === '23502') {
      res.status(HttpStatus.BAD_REQUEST).json({
        statusCode: HttpStatus.BAD_REQUEST,
        message: `Missing required field: ${exception.column}`,
      });
      return;
    }

    this.logger.error(exception?.message ?? exception, exception?.stack);
    res.status(HttpStatus.INTERNAL_SERVER_ERROR).json({
      statusCode: HttpStatus.INTERNAL_SERVER_ERROR,
      message: 'Internal server error',
    });
  }
}

export function forbidden(message = 'Not allowed'): never {
  throw new ForbiddenException(message);
}

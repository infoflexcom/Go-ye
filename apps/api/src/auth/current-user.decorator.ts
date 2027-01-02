import { ExecutionContext, createParamDecorator } from '@nestjs/common';
import { RequestUser } from '../db/db.service';
import { AuthedRequest } from './authed-request';

/**
 * Injects the authenticated caller.
 *
 * NOTE: controllers deliberately use `@Req() req: AuthedRequest` + `callerOf(req)`
 * instead of a custom param decorator. @nestjs/swagger's parameter explorer needs
 * design:paramtypes for every handler argument; a custom decorator has none and
 * crashes SwaggerModule.createDocument ("Cannot read properties of undefined").
 * This helper stays for non-HTTP contexts (cron/queue) where Swagger is not involved.
 */
export const CurrentUser = createParamDecorator(
  (_data: unknown, ctx: ExecutionContext): RequestUser => {
    const req = ctx.switchToHttp().getRequest<AuthedRequest>();
    if (!req.user) throw new Error('CurrentUser requires JwtAuthGuard');
    return req.user;
  },
);

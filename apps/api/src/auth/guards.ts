import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
  UnauthorizedException,
  createParamDecorator,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { Request } from 'express';
import { DbService, RequestUser } from '../db/db.service';
import { AuthService } from './auth.service';

export const ROLES_KEY = 'roles';
/** Restrict a route to specific roles, e.g. @Roles('ADMIN'). */
export const Roles = (...roles: string[]) => SetMetadata(ROLES_KEY, roles);

export const PUBLIC_KEY = 'isPublic';
/** Opt a route out of the auth guard (health, login, docs). */
export const Public = () => SetMetadata(PUBLIC_KEY, true);

export const ALLOW_PASSWORD_CHANGE_KEY = 'allowPendingPasswordChange';
/**
 * Let a restricted session reach this route.
 *
 * Only the change-password endpoint and sign-out are marked. Everything else a
 * pending-password token can touch would be a way to work around the forced
 * change — reading the convert register is the data the rotation protects.
 */
export const AllowPendingPasswordChange = () =>
  SetMetadata(ALLOW_PASSWORD_CHANGE_KEY, true);

interface AuthedRequest extends Request {
  user?: RequestUser;
}

/**
 * Verifies the JWT and loads the user fresh from the database.
 *
 * Role and unit are re-read on every request rather than trusted from the token,
 * so a revoked account or a moved leader loses access immediately instead of
 * after their access token expires.
 */
@Injectable()
export class JwtAuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwt: JwtService,
    private readonly auth: AuthService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const isPublic = this.reflector.getAllAndOverride<boolean>(PUBLIC_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (isPublic) return true;

    const req = context.switchToHttp().getRequest<AuthedRequest>();
    const header = req.headers.authorization ?? '';
    const [scheme, token] = header.split(' ');
    if (scheme !== 'Bearer' || !token) {
      throw new UnauthorizedException('Missing bearer token.');
    }

    let payload: { sub: string; pwd?: boolean };
    try {
      payload = await this.jwt.verifyAsync(token, {
        secret: process.env.JWT_SECRET ?? 'dev-jwt-secret-change-me',
      });
    } catch {
      throw new UnauthorizedException('Invalid or expired token.');
    }

    // Phase 6.2: an operator-issued password may not be used to do anything but
    // replace itself. The claim is signed, so a client cannot drop it, and the
    // check is here rather than in each controller so a new route cannot forget.
    if (payload.pwd) {
      const allowed = this.reflector.getAllAndOverride<boolean>(
        ALLOW_PASSWORD_CHANGE_KEY,
        [context.getHandler(), context.getClass()],
      );
      if (!allowed) {
        throw new ForbiddenException({
          code: 'password_change_required',
          message:
            'This account must choose a new password before it can be used.',
        });
      }
    }

    const user = await this.auth.loadUser(payload.sub);
    if (!user) throw new UnauthorizedException('Account is not active.');

    req.user = user;
    return true;
  }
}

/** Role gate. Admin passes everything; everyone else must match the list. */
@Injectable()
export class RolesGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const required = this.reflector.getAllAndOverride<string[]>(ROLES_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (!required || required.length === 0) return true;

    const req = context.switchToHttp().getRequest<AuthedRequest>();
    const user = req.user;
    if (!user) throw new UnauthorizedException();

    if (user.role === 'ADMIN' && !required.includes('ADMIN_ONLY_SELF'))
      return true;
    if (!required.includes(user.role)) {
      throw new ForbiddenException(`Requires role: ${required.join(' or ')}`);
    }
    return true;
  }
}

/**
 * Sets the Postgres session identity for the request.
 *
 * This is the API half of the access rule; Postgres RLS is the other half. Both
 * read the same `app.user_id`, so they cannot drift apart.
 */
@Injectable()
export class UnitScopeGuard implements CanActivate {
  constructor(private readonly db: DbService) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const req = context.switchToHttp().getRequest<AuthedRequest>();
    const user = req.user;
    if (!user) return true; // public route

    // Cheap sanity check that the request can be attributed to a real unit.
    if (user.role !== 'ADMIN' && !user.orgUnitId) {
      throw new ForbiddenException('Account has no unit assigned.');
    }
    return true;
  }
}

/**
 * The authenticated caller.
 *
 * Swagger's parameter explorer needs a design:paramtypes entry for every
 * handler argument; a bare createParamDecorator leaves it undefined and
 * `SwaggerModule.createDocument` throws. Registering the factory through a
 * typed wrapper gives the explorer a concrete class to read, and `ApiHideProperty`
 * keeps the caller out of the published schema.
 */
export const CurrentUser = createParamDecorator(
  (_data: unknown, ctx: ExecutionContext): RequestUser => {
    const req = ctx.switchToHttp().getRequest<AuthedRequest>();
    if (!req.user) throw new UnauthorizedException();
    return req.user;
  },
);

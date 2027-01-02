import { UnauthorizedException } from '@nestjs/common';
import { Request } from 'express';
import { RequestUser } from '../db/db.service';

/** Express request with the authenticated caller attached by JwtAuthGuard. */
export interface AuthedRequest extends Request {
  user?: RequestUser;
}

export function callerOf(req: AuthedRequest): RequestUser {
  if (!req.user) throw new UnauthorizedException();
  return req.user;
}

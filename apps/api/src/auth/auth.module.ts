import { Global, Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { APP_GUARD } from '@nestjs/core';
import { AuthController } from './auth.controller';
import { AuthService } from './auth.service';
import { JwtAuthGuard, RolesGuard, UnitScopeGuard } from './guards';
import { ChannelSmsProvider, SMS_PROVIDER } from './sms.provider';

@Global()
@Module({
  imports: [JwtModule.register({})],
  controllers: [AuthController],
  providers: [
    AuthService,
    { provide: SMS_PROVIDER, useClass: ChannelSmsProvider },
    // Order matters: authenticate, then authorise, then scope.
    { provide: APP_GUARD, useClass: JwtAuthGuard },
    { provide: APP_GUARD, useClass: RolesGuard },
    { provide: APP_GUARD, useClass: UnitScopeGuard },
  ],
  exports: [AuthService, JwtModule],
})
export class AuthModule {}

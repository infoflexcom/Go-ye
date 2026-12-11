import { Body, Controller, HttpCode, Post, UseGuards } from '@nestjs/common';
import {
  ApiNoContentResponse,
  ApiOkResponse,
  ApiOperation,
  ApiProperty,
  ApiTags,
} from '@nestjs/swagger';
import {
  AuthResultModel,
  OTPRequestedModel,
  TokenPairModel,
} from '../common/api-models';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import {
  IsEmail,
  IsString,
  Length,
  Matches,
  MinLength,
  ValidateIf,
} from 'class-validator';
import { AllowPendingPasswordChange, Public } from './guards';
import { CurrentUser } from './guards';
import { RequestUser } from '../db/db.service';
import { AuthService } from './auth.service';

/**
 * Rate limits are strict in production and relaxed only when explicitly
 * configured (the hierarchy suite logs in ~11 users from one IP, which would
 * otherwise trip the SMS-pumping defence it is meant to prove).
 */
const OTP_REQUESTS_PER_10MIN = Number(process.env.RATE_LIMIT_OTP_REQUEST ?? 5);
const OTP_VERIFY_PER_10MIN = Number(process.env.RATE_LIMIT_OTP_VERIFY ?? 10);
const LOGIN_PER_MINUTE = Number(process.env.RATE_LIMIT_LOGIN ?? 10);
const REFRESH_PER_MINUTE = Number(process.env.RATE_LIMIT_REFRESH ?? 30);

export class RequestOtpDto {
  @ApiProperty({ example: '+2348012345678' })
  @IsString()
  @Matches(/^\+?[\d\s-]{7,20}$/, {
    message: 'phone must be a valid phone number',
  })
  phone: string;
}

export class VerifyOtpDto {
  @ApiProperty({ example: '+2348012345678' })
  @IsString()
  @Matches(/^\+?[\d\s-]{7,20}$/, {
    message: 'phone must be a valid phone number',
  })
  phone: string;

  @ApiProperty({ example: '123456', minLength: 6, maxLength: 6 })
  @IsString()
  @Length(6, 6, { message: 'code must be exactly 6 digits' })
  code: string;
}

export class PasswordLoginDto {
  @ApiProperty({ example: 'admin@goye.test' })
  @IsEmail()
  email: string;

  @ApiProperty({ example: 'GoYeAdminPass2026' })
  @IsString()
  @MinLength(1)
  password: string;
}

/**
 * Password rules, stated once.
 *
 * 12 characters minimum and no character-class requirements: length is what
 * resists guessing, and composition rules mostly produce `Password1!` and a
 * sticky note. The blocklist covers the values an operator-placed password is
 * most likely to be, so the forced change cannot be satisfied by re-entering
 * the bootstrap password with a capital letter.
 */
const PASSWORD_MIN = 12;
const COMMON_PASSWORDS = new Set([
  'password1234',
  'password12345',
  'administrator',
  'administrator1',
  'goyeadmin2026',
  'changeme1234',
  'qwertyuiop12',
  'letmein12345',
]);

export class ChangePasswordDto {
  @ApiProperty({ description: 'The password you were issued' })
  @IsString()
  @MinLength(1)
  currentPassword: string;

  @ApiProperty({
    minLength: PASSWORD_MIN,
    description: `At least ${PASSWORD_MIN} characters, not a common password.`,
    example: 'the-green-palm-branch',
  })
  @IsString()
  @MinLength(PASSWORD_MIN)
  @ValidateIf(
    (o: ChangePasswordDto) =>
      !COMMON_PASSWORDS.has(o.newPassword.toLowerCase()),
  )
  newPassword: string;
}

export class RefreshDto {
  @ApiProperty({ description: 'Refresh token issued by login/verify' })
  @IsString()
  @MinLength(10)
  refreshToken: string;
}

@ApiTags('auth')
@Controller('auth')
@UseGuards(ThrottlerGuard)
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Public()
  @Post('otp/request')
  @HttpCode(200)
  // Stops SMS-pumping and OTP brute force; 5 codes / 10 min / IP by default.
  @Throttle({ default: { limit: OTP_REQUESTS_PER_10MIN, ttl: 600_000 } })
  @ApiOperation({
    summary: 'Send a 6-digit login code by SMS (mock provider in dev)',
  })
  @ApiOkResponse({ type: OTPRequestedModel })
  requestOtp(@Body() dto: RequestOtpDto): Promise<OTPRequestedModel> {
    return this.auth.requestOtp(dto.phone);
  }

  @Public()
  @Post('otp/verify')
  @HttpCode(200)
  @Throttle({ default: { limit: OTP_VERIFY_PER_10MIN, ttl: 600_000 } })
  @ApiOperation({
    summary: 'Exchange phone + code for access and refresh tokens',
  })
  @ApiOkResponse({ type: AuthResultModel })
  verifyOtp(@Body() dto: VerifyOtpDto): Promise<AuthResultModel> {
    return this.auth.verifyOtp(dto.phone, dto.code);
  }

  @Public()
  @Post('login')
  @HttpCode(200)
  @Throttle({ default: { limit: LOGIN_PER_MINUTE, ttl: 60_000 } })
  @ApiOperation({ summary: 'Email + password login (admin accounts)' })
  @ApiOkResponse({ type: AuthResultModel })
  login(@Body() dto: PasswordLoginDto): Promise<AuthResultModel> {
    return this.auth.loginWithPassword(dto.email, dto.password);
  }

  @Public()
  @Post('refresh')
  @HttpCode(200)
  @Throttle({ default: { limit: REFRESH_PER_MINUTE, ttl: 60_000 } })
  @ApiOperation({ summary: 'Rotate a refresh token' })
  @ApiOkResponse({ type: TokenPairModel })
  refresh(@Body() dto: RefreshDto): Promise<TokenPairModel> {
    return this.auth.refresh(dto.refreshToken);
  }

  /**
   * Phase 6.2 — the one thing a pending-password session may do.
   *
   * Returns a fresh, unrestricted session so the app can go straight to the
   * dashboard without asking for the password it just set. Every other refresh
   * token for the account was revoked by the change.
   */
  @AllowPendingPasswordChange()
  @Post('password/change')
  @HttpCode(200)
  @Throttle({ default: { limit: LOGIN_PER_MINUTE, ttl: 60_000 } })
  @ApiOperation({
    summary: 'Replace an operator-issued password (clears mustChangePassword)',
  })
  @ApiOkResponse({ type: AuthResultModel })
  async changePassword(
    @CurrentUser() user: RequestUser,
    @Body() dto: ChangePasswordDto,
  ): Promise<AuthResultModel> {
    await this.auth.changePassword(
      user.id,
      dto.currentPassword,
      dto.newPassword,
    );
    return this.auth.sessionAfterPasswordChange(user.id);
  }

  @AllowPendingPasswordChange()
  @Public()
  @Post('logout')
  @HttpCode(204)
  @ApiOperation({ summary: 'Revoke a refresh token' })
  @ApiNoContentResponse({ description: 'Token revoked; no body.' })
  async logout(@Body() dto: RefreshDto): Promise<void> {
    await this.auth.logout(dto.refreshToken);
  }
}

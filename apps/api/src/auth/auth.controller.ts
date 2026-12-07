import { Body, Controller, HttpCode, Post, UseGuards } from '@nestjs/common';
import { ApiOperation, ApiTags } from '@nestjs/swagger';
import { Throttle, ThrottlerGuard } from '@nestjs/throttler';
import { IsEmail, IsString, Length, Matches, MinLength } from 'class-validator';
import { Public } from './guards';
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

class RequestOtpDto {
  @IsString()
  @Matches(/^\+?[\d\s-]{7,20}$/, {
    message: 'phone must be a valid phone number',
  })
  phone: string;
}

class VerifyOtpDto {
  @IsString()
  @Matches(/^\+?[\d\s-]{7,20}$/, {
    message: 'phone must be a valid phone number',
  })
  phone: string;

  @IsString()
  @Length(6, 6, { message: 'code must be exactly 6 digits' })
  code: string;
}

class PasswordLoginDto {
  @IsEmail()
  email: string;

  @IsString()
  @MinLength(1)
  password: string;
}

class RefreshDto {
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
  requestOtp(@Body() dto: RequestOtpDto) {
    return this.auth.requestOtp(dto.phone);
  }

  @Public()
  @Post('otp/verify')
  @HttpCode(200)
  @Throttle({ default: { limit: OTP_VERIFY_PER_10MIN, ttl: 600_000 } })
  @ApiOperation({
    summary: 'Exchange phone + code for access and refresh tokens',
  })
  verifyOtp(@Body() dto: VerifyOtpDto) {
    return this.auth.verifyOtp(dto.phone, dto.code);
  }

  @Public()
  @Post('login')
  @HttpCode(200)
  @Throttle({ default: { limit: LOGIN_PER_MINUTE, ttl: 60_000 } })
  @ApiOperation({ summary: 'Email + password login (admin accounts)' })
  login(@Body() dto: PasswordLoginDto) {
    return this.auth.loginWithPassword(dto.email, dto.password);
  }

  @Public()
  @Post('refresh')
  @HttpCode(200)
  @Throttle({ default: { limit: REFRESH_PER_MINUTE, ttl: 60_000 } })
  @ApiOperation({ summary: 'Rotate a refresh token' })
  refresh(@Body() dto: RefreshDto) {
    return this.auth.refresh(dto.refreshToken);
  }

  @Public()
  @Post('logout')
  @HttpCode(204)
  @ApiOperation({ summary: 'Revoke a refresh token' })
  async logout(@Body() dto: RefreshDto): Promise<void> {
    await this.auth.logout(dto.refreshToken);
  }
}

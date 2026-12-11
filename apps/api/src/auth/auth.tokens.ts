import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto';

/** Small helpers that keep OTP codes and refresh tokens out of plaintext storage. */
export function sha256(value: string): string {
  return createHmac('sha256', process.env.TOKEN_PEPPER ?? 'goye-dev-pepper')
    .update(value)
    .digest('hex');
}

export function hashMatches(stored: string, candidate: string): boolean {
  const a = Buffer.from(stored);
  const b = Buffer.from(sha256(candidate));
  return a.length === b.length && timingSafeEqual(a, b);
}

/** 6 digits, uniformly distributed. */
export function generateOtp(): string {
  return randomBytes(4)
    .readUInt32BE(0)
    .toString()
    .padStart(10, '0')
    .slice(0, 6);
}

export function generateRefreshToken(): string {
  return randomBytes(48).toString('base64url');
}

export function normalizePhone(phone: string): string {
  const digits = phone.replace(/[^\d+]/g, '');
  return digits.startsWith('+') ? digits : `+${digits}`;
}

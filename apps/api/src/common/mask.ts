/**
 * Audit responses never show a whole phone number. Only the last three digits
 * are kept, so an Admin can tell two entries apart without the number itself
 * being copied out of the audit log. Non-digit characters are dropped first, so
 * "+234 801 234 5678" becomes "••••••••678".
 */
export function maskPhone(value: unknown): unknown {
  if (typeof value !== 'string') return value;
  const digits = value.replace(/\D/g, '');
  if (digits.length === 0) return value;
  const last3 = digits.slice(-3);
  return '•'.repeat(Math.max(0, digits.length - 3)) + last3;
}

/**
 * Returns a copy of an audit snapshot with every `phone` key masked. Applied to
 * before/after values of convert and member audit rows, nowhere else.
 */
export function maskAuditValues(
  values: Record<string, unknown> | null | undefined,
): Record<string, unknown> {
  const out: Record<string, unknown> = {};
  for (const [key, value] of Object.entries(values ?? {})) {
    out[key] = key === 'phone' ? maskPhone(value) : value;
  }
  return out;
}

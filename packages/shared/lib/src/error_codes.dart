// GENERATED FILE — do not edit by hand.
// Regenerate: python3 tools/gen_dart_client.py
// ignore_for_file: type=lint

/// Every error code the API can send (mirrors src/common/error-codes.ts).
/// The app translates these; it never shows the English `message`
/// when a translation exists.
const Set<String> goyeErrorCodes = <String>{
  'invalid_credentials',
  'account_locked',
  'invalid_code',
  'code_expired',
  'no_account_for_number',
  'session_expired',
  'not_signed_in',
  'outside_scope',
  'role_not_allowed',
  'validation_failed',
  'name_too_short',
  'invalid_phone',
  'invalid_email',
  'invalid_uuid',
  'consent_required',
  'unit_required',
  'field_required',
  'not_found',
  'duplicate_value',
  'already_removed',
  'unknown_entity',
  'cap_reached',
  'vendor_refused',
  'channel_not_configured',
  'conflict_recorded',
  'database_unavailable',
  'internal_error',
};

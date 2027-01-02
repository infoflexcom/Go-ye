/**
 * Error catalogue (Phase 4.5).
 *
 * The client is multi-lingual and the API is not. Every error the app can show
 * a user therefore carries a stable `code`, and the app looks the sentence up in
 * the reader's language. The English `message` stays in the payload — it is what
 * a log reader, a curl session and the API documentation see — but a client that
 * has a translation never displays it.
 *
 * Why a code and not the English text as the key: a support call quotes the
 * English sentence verbatim, a copy edit must not break a translation, and two
 * different problems ("wrong password" and "no such account") may deliberately
 * share one sentence. The code is the contract; the sentence is presentation.
 *
 * Adding a code here is a contract change: `tools/gen_dart_client.py` copies the
 * list into the Dart client, so the app cannot reference a code the API does not
 * send, and `check_dart_client.py` fails the build if the app uses one that is
 * missing a translation.
 */
export const ERROR_CODES = [
  // --- authentication and session
  'invalid_credentials',
  'account_locked',
  'invalid_code',
  'code_expired',
  'no_account_for_number',
  'session_expired',
  'not_signed_in',
  // --- authorisation
  'outside_scope',
  'role_not_allowed',
  // --- validation, by field group
  'validation_failed',
  'name_too_short',
  'invalid_phone',
  'invalid_email',
  'invalid_uuid',
  'consent_required',
  'unit_required',
  'field_required',
  // --- records
  'not_found',
  'duplicate_value',
  'already_removed',
  'unknown_entity',
  // --- messaging
  'cap_reached',
  'vendor_refused',
  'channel_not_configured',
  // --- storage and sync
  'conflict_recorded',
  'database_unavailable',
  'internal_error',
] as const;

export type ErrorCode = (typeof ERROR_CODES)[number];

/** Shape of the JSON body every failed request returns. */
export interface ApiErrorBody {
  statusCode: number;
  error?: string;
  message: string;
  code: ErrorCode;
  /** Field-level problems for a validation failure, keyed by field name. */
  fields?: Record<string, string>;
}

/**
 * Maps a class-validator constraint to a catalogue code so the app can render
 * "is required" or "phone must be a valid number" in its own language. An
 * unknown constraint keeps `validation_failed`, which the app shows verbatim.
 */
export function codeForConstraint(constraint: string): ErrorCode {
  switch (constraint) {
    case 'isString':
    case 'isNotEmpty':
    case 'isDefined':
      return 'field_required';
    case 'minLength':
      return 'name_too_short';
    case 'matches':
      return 'invalid_phone';
    case 'isEmail':
      return 'invalid_email';
    case 'isUuid':
      return 'invalid_uuid';
    case 'isIn':
      return 'validation_failed';
    default:
      return 'validation_failed';
  }
}

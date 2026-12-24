import 'package:goye_api/goye_api.dart';

import 'language.dart';

/// Turns an API error code into a sentence in the reader's language (Phase 4.5).
///
/// The API always sends English prose as `message` because its logs, its docs and
/// `curl` need one language. That prose is the wrong thing to show a Yoruba
/// speaker in Ibadan, so every error also carries a stable `code`, and this is
/// where the code becomes words.
///
/// When the code is unknown or absent the English message is used rather than the
/// generic "something went wrong": a slightly foreign sentence that names the
/// actual problem beats a native sentence that says nothing.
String translateError(String? code, String fallback, Strings strings) {
  if (code == null) return fallback;
  final String key = 'error_$code';
  // `raw` returns the key itself when it is missing, which is how the caller can
  // tell "no translation" from "translation is literally the key".
  final String translated = strings.raw(key);
  if (translated == key) return fallback;
  return translated;
}

/// `context.strings.errorText(e)` — the sentence to show for an API failure.
extension ApiErrorText on Strings {
  String errorText(Object error) {
    if (error is ApiException) return translateError(error.code, error.message, this);
    return '$error';
  }
}

import '../data/sync_providers.dart';
import 'language.dart';

/// The sentence shown when the server refused a change the person made.
///
/// Worded from the status code, not the server's English text, so it reads in the
/// person's own language. 403 is the one that matters most in the field: the
/// person or the parish is outside the leader's subtree.
String refusalSentence(Strings strings, RejectedWrite? rejected) {
  final int code = rejected?.statusCode ?? 0;
  if (code == 403) return strings.get('refusedOutOfScope');
  if (code == 404) return strings.get('refusedGone');
  return strings.get('refusedGeneric');
}

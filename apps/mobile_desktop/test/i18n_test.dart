import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/error_text.dart';
import 'package:goye/common/language.dart';
import 'package:goye_api/goye_api.dart';

/// Phase 4.5 — the catalogue itself.
///
/// No Flutter SDK runs in the review sandbox, so these assertions are the only
/// thing standing between a typo and a screen that silently falls back to
/// English. They are deliberately paranoid: every language complete, every key
/// carrying the same placeholders in every language, and no key that collides
/// with another.
void main() {
  group('the string catalogue', () {
    test('has no gaps in any of the six languages', () {
      for (final GoYeLanguage language in GoYeLanguage.values) {
        expect(
          Strings.missing(language),
          isEmpty,
          reason: '${language.label} is missing keys',
        );
      }
    });

    test('every key has the same placeholders in every language', () {
      final RegExp placeholder = RegExp(r'\{(\w+)\}');
      final List<String> problems = <String>[];

      Strings.values.forEach((String key, Map<GoYeLanguage, String> byLang) {
        final Set<String> expected =
            placeholder.allMatches(byLang[GoYeLanguage.en] ?? '').map(
              (RegExpMatch m) => m.group(1)!,
            ).toSet();
        for (final GoYeLanguage language in GoYeLanguage.values) {
          final Set<String> actual =
              placeholder.allMatches(byLang[language] ?? '').map(
                (RegExpMatch m) => m.group(1)!,
              ).toSet();
          if (!expected.containsAll(actual) || !actual.containsAll(expected)) {
            problems.add(
              '$key/${language.name}: expected $expected, found $actual',
            );
          }
        }
      });

      expect(problems, isEmpty, reason: problems.join('\n'));
    });

    test('a missing key falls back to English rather than to nothing', () {
      const Strings strings = Strings(GoYeLanguage.yo);
      expect(strings.raw('signIn'), isNot('signIn'));
      expect(strings.raw('thisKeyDoesNotExist'), 'thisKeyDoesNotExist');
    });

    test('placeholders are substituted, and unknown ones stay visible', () {
      const Strings strings = Strings(GoYeLanguage.en);
      final String filled = strings.get('messagesSentOf', <String, Object?>{
        'used': 12,
        'cap': 50,
      });
      expect(filled, contains('12'));
      expect(filled, contains('50'));
      // A placeholder the caller forgot to fill must not vanish silently.
      expect(
        strings.get('messagesSentOf', <String, Object?>{'used': 1}),
        contains('{cap}'),
      );
    });

    test('the short offline badge is a different string from the sentence', () {
      const Strings strings = Strings(GoYeLanguage.en);
      expect(strings.raw('offlineShort'), isNot(strings.raw('offline')));
      expect(strings.raw('offlineShort').length,
          lessThan(strings.raw('offline').length));
    });

    test('the date pattern is unambiguous when read aloud', () {
      const Strings strings = Strings(GoYeLanguage.en);
      // 07 Dec 2026 — not 12/07/2026, which has shipped the wrong date before.
      final String formatted = strings.dateFormat(pattern: 'dd MMM yyyy')
          .format(DateTime(2026, 12, 7));
      expect(formatted, contains('Dec'));
      expect(formatted, contains('07'));
    });
  });

  group('error codes become sentences', () {
    test('every API error code has a translation', () {
      const Strings strings = Strings(GoYeLanguage.en);
      for (final String code in goyeErrorCodesForTest) {
        final String sentence = translateError(code, 'fallback', strings);
        expect(
          sentence,
          isNot('fallback'),
          reason: 'error_$code is not in the catalogue',
        );
        expect(sentence, isNot('error_$code'));
      }
    });

    test('sign-in failures read in the user\'s language', () {
      const Strings yoruba = Strings(GoYeLanguage.yo);
      final String english = const Strings(GoYeLanguage.en)
          .raw('error_invalid_credentials');
      final String yorubaSentence =
          translateError('invalid_credentials', 'Invalid credentials.', yoruba);
      expect(yorubaSentence, isNot('Invalid credentials.'));
      expect(yorubaSentence, isNot(english));
    });

    test('the generated client and the app agree on the code list', () {
      expect(goyeErrorCodesForTest, _expectedCodes.toSet());
    });

    test('an unknown or absent code falls back to the API message', () {
      const Strings strings = Strings(GoYeLanguage.ha);
      expect(
        translateError('some_future_code', 'Something new failed.', strings),
        'Something new failed.',
      );
      expect(translateError(null, 'Something failed.', strings),
          'Something failed.');
    });
  });
}

/// The codes the generated client knows about — read from the generated file so
/// this test fails the moment the API grows a code the app cannot say.
final Set<String> goyeErrorCodesForTest = goyeErrorCodes;

const List<String> _expectedCodes = <String>[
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
];

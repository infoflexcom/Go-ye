import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/local_store.dart';
import '../data/session.dart';

/// Languages the portal ships in (docs/MASTER_SPEC.md: EN, Yoruba, Hausa,
/// Igbo, French, Pidgin). The API already stores a language per user and per
/// convert, so the UI language travels with the account.
enum GoYeLanguage {
  en('EN', 'English'),
  yo('Yoruba', 'Yorùbá'),
  ha('Hausa', 'Hausa'),
  ig('Igbo', 'Igbo'),
  fr('French', 'Français'),
  pcm('Pidgin', 'Pidgin');

  const GoYeLanguage(this.apiCode, this.label);

  /// The code the API stores (matches the `LANGUAGES` enum in the backend).
  final String apiCode;

  /// The locale handed to `MaterialApp`.
  ///
  /// Only English and French are backed by Flutter's own Material/Cupertino
  /// translations today; Yoruba, Hausa, Igbo and Pidgin fall back to English for
  /// framework strings (dates, dialogs) while our own [Strings] table still
  /// renders the app's words in that language. D-19 tracks the ARB migration.
  String get materialLocaleTag =>
      this == GoYeLanguage.fr ? 'fr' : 'en';

  /// BCP-47 language subtag, for the translation toolchain and locale files.
  String get tag => switch (this) {
    GoYeLanguage.en => 'en',
    GoYeLanguage.yo => 'yo',
    GoYeLanguage.ha => 'ha',
    GoYeLanguage.ig => 'ig',
    GoYeLanguage.fr => 'fr',
    GoYeLanguage.pcm => 'pcm',
  };

  /// Native label, so the switcher is readable to the person using it.
  final String label;

  /// Reads either the name the API stores (`'Yoruba'`) or the BCP-47 tag a
  /// device locale or a saved preference may carry (`'yo'`, `'fr'`).
  ///
  /// Both spellings reach this method: the API stores names, while the
  /// preference the switcher writes could be either depending on the build.
  static GoYeLanguage fromApiCode(String? code) {
    final String needle = (code ?? '').trim().toLowerCase();
    if (needle.isEmpty) return GoYeLanguage.en;
    for (final GoYeLanguage language in GoYeLanguage.values) {
      if (language.apiCode.toLowerCase() == needle ||
          language.tag.toLowerCase() == needle) {
        return language;
      }
    }
    return GoYeLanguage.en;
  }
}

/// Minimal in-app localisation.
///
/// Deliberately not `flutter_localizations` ARB tooling yet: the strings the
/// shell needs are few, and a plain map keeps every translation reviewable in
/// one file. The switcher scaffold only has to prove that changing language
/// re-renders the shell; D-19 records the migration to ARB before Phase 7
/// (Training & Adoption) when the full string set is final.
class Strings {
  const Strings(this.language);

  final GoYeLanguage language;

  static const Map<String, Map<GoYeLanguage, String>> _values =
      <String, Map<GoYeLanguage, String>>{
        'signIn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Sign in',
          GoYeLanguage.yo: 'Wọlé',
          GoYeLanguage.ha: 'Shiga',
          GoYeLanguage.ig: 'Banye',
          GoYeLanguage.fr: 'Se connecter',
          GoYeLanguage.pcm: 'Sign in',
        },
        'email': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Email',
          GoYeLanguage.yo: 'Ímeèlì',
          GoYeLanguage.ha: 'Imel',
          GoYeLanguage.ig: 'Email',
          GoYeLanguage.fr: 'E-mail',
          GoYeLanguage.pcm: 'Email',
        },
        'password': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Password',
          GoYeLanguage.yo: 'Ọ̀rọ̀ ìkọ̀kọ̀',
          GoYeLanguage.ha: 'Kalmar sirri',
          GoYeLanguage.ig: 'Okwuntụghe',
          GoYeLanguage.fr: 'Mot de passe',
          GoYeLanguage.pcm: 'Password',
        },
        'phone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Phone number',
          GoYeLanguage.yo: 'Nọ́mbà tẹlifóònù',
          GoYeLanguage.ha: 'Lambar waya',
          GoYeLanguage.ig: 'Nọmba ekwentị',
          GoYeLanguage.fr: 'Téléphone',
          GoYeLanguage.pcm: 'Phone number',
        },
        'sendCode': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Send me a code',
          GoYeLanguage.yo: 'Fún mi ní kóòdù',
          GoYeLanguage.ha: 'Aika min lamba',
          GoYeLanguage.ig: 'Zitere m koodu',
          GoYeLanguage.fr: 'Envoyez-moi un code',
          GoYeLanguage.pcm: 'Send me code',
        },
        'code': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Six-digit code',
          GoYeLanguage.yo: 'Kóòdù ẹ̀mẹ́fà',
          GoYeLanguage.ha: 'Lambar lambobi shida',
          GoYeLanguage.ig: 'Koodu ọnụọgụ isii',
          GoYeLanguage.fr: 'Code à six chiffres',
          GoYeLanguage.pcm: 'Six-digit code',
        },
        'verify': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Verify',
          GoYeLanguage.yo: 'Ìjẹ́rìí',
          GoYeLanguage.ha: 'Tabbatar',
          GoYeLanguage.ig: 'Nyochaa',
          GoYeLanguage.fr: 'Vérifier',
          GoYeLanguage.pcm: 'Confirm',
        },
        'language': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Language',
          GoYeLanguage.yo: 'Èdè',
          GoYeLanguage.ha: 'Harshe',
          GoYeLanguage.ig: 'Asụsụ',
          GoYeLanguage.fr: 'Langue',
          GoYeLanguage.pcm: 'Language',
        },
        'dashboard': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Dashboard',
          GoYeLanguage.yo: 'Pátákó ìṣàkóso',
          GoYeLanguage.ha: 'Dashbod',
          GoYeLanguage.ig: 'Dashboọdụ',
          GoYeLanguage.fr: 'Tableau de bord',
          GoYeLanguage.pcm: 'Dashboard',
        },
        'converts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Converts',
          GoYeLanguage.yo: 'Àwọn tí ó yí padà',
          GoYeLanguage.ha: 'Masu juyawa',
          GoYeLanguage.ig: 'Ndị tụgharịrị',
          GoYeLanguage.fr: 'Convertis',
          GoYeLanguage.pcm: 'Converts',
        },
        'members': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Members',
          GoYeLanguage.yo: 'Àwọn ọmọ ẹgbẹ́',
          GoYeLanguage.ha: 'Mambobi',
          GoYeLanguage.ig: 'Ndị otu',
          GoYeLanguage.fr: 'Membres',
          GoYeLanguage.pcm: 'Members',
        },
        'followUp': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Follow-Up',
          GoYeLanguage.yo: 'Ìtọ́jú',
          GoYeLanguage.ha: 'Bibiya',
          GoYeLanguage.ig: 'Nlekọta',
          GoYeLanguage.fr: 'Suivi',
          GoYeLanguage.pcm: 'Follow-up',
        },
        'tracts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Tracts',
          GoYeLanguage.yo: 'Ìwé ìwàásù',
          GoYeLanguage.ha: 'Takardu',
          GoYeLanguage.ig: 'Akwụkwọ',
          GoYeLanguage.fr: 'Tracts',
          GoYeLanguage.pcm: 'Tracts',
        },
        'messages': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Messages',
          GoYeLanguage.yo: 'Àwọn ìfiránṣẹ́',
          GoYeLanguage.ha: 'Saƙonni',
          GoYeLanguage.ig: 'Ozi',
          GoYeLanguage.fr: 'Messages',
          GoYeLanguage.pcm: 'Messages',
        },
        'units': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Units',
          GoYeLanguage.yo: 'Àwọn ẹ̀ka',
          GoYeLanguage.ha: 'Rukunoni',
          GoYeLanguage.ig: 'Ngalaba',
          GoYeLanguage.fr: 'Unités',
          GoYeLanguage.pcm: 'Units',
        },
        'signOut': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Sign out',
          GoYeLanguage.yo: 'Jáde',
          GoYeLanguage.ha: 'Fita',
          GoYeLanguage.ig: 'Pụọ',
          GoYeLanguage.fr: 'Déconnexion',
          GoYeLanguage.pcm: 'Comot',
        },
        'offline': <GoYeLanguage, String>{
          GoYeLanguage.en: 'You are offline — changes are saved on this device.',
          GoYeLanguage.yo: 'O kò ní íńtánẹ́ẹ̀tì — a ti fi àwọn àyípadà pamọ́.',
          GoYeLanguage.ha: 'Ba ka da intanet — an ajiye canje-canje a wayar.',
          GoYeLanguage.ig: 'Ị nọghị na intanet — echekwara mgbanwe na ngwaọrụ a.',
          GoYeLanguage.fr: 'Hors ligne — les modifications sont enregistrées.',
          GoYeLanguage.pcm: 'You no get network — we save am for your phone.',
        },
        'more': <GoYeLanguage, String>{
          GoYeLanguage.en: 'More',
          GoYeLanguage.yo: 'Síi',
          GoYeLanguage.ha: 'Ƙari',
          GoYeLanguage.ig: 'Ọzọ',
          GoYeLanguage.fr: 'Plus',
          GoYeLanguage.pcm: 'More',
        },
        'today': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Today',
          GoYeLanguage.yo: 'Òní',
          GoYeLanguage.ha: 'Yau',
          GoYeLanguage.ig: 'Taa',
          GoYeLanguage.fr: "Aujourd'hui",
          GoYeLanguage.pcm: 'Today',
        },
        'admin': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Global',
          GoYeLanguage.yo: 'Káríayé',
          GoYeLanguage.ha: 'Duniya',
          GoYeLanguage.ig: 'Uwa niile',
          GoYeLanguage.fr: 'Global',
          GoYeLanguage.pcm: 'Global',
        },
      };

  String get(String key) =>
      _values[key]?[language] ?? _values[key]?[GoYeLanguage.en] ?? key;
}

/// Current UI language. Persisted by the shell; defaults to English.
class LanguageController extends Notifier<GoYeLanguage> {
  static const String _key = 'ui_language';

  @override
  GoYeLanguage build() => GoYeLanguage.en;

  Future<void> load() async {
    final LocalStore store = ref.read(localStoreProvider);
    await store.open();
    final Object? saved = await store.read(_key);
    if (saved is String) state = GoYeLanguage.fromApiCode(saved);
  }

  Future<void> select(GoYeLanguage language) async {
    state = language;
    await ref.read(localStoreProvider).write(_key, language.apiCode);
  }
}

final NotifierProvider<LanguageController, GoYeLanguage> languageProvider =
    NotifierProvider<LanguageController, GoYeLanguage>(LanguageController.new);

/// Convenience for widgets.
final Provider<Strings> stringsProvider = Provider<Strings>(
  (Ref ref) => Strings(ref.watch(languageProvider)),
);

/// Localised strings, e.g. `context.strings.get('signIn')`.
extension GoYeLocalisation on BuildContext {
  Strings get strings => ProviderScope.containerOf(this).read(stringsProvider);
}

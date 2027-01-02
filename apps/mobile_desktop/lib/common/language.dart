import 'package:flutter/widgets.dart' show BuildContext, Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import '../data/local_store.dart';
import '../data/session.dart';

/// Languages the portal ships in (docs/MASTER_SPEC.md: EN, Yoruba, Hausa,
/// Igbo, French, Pidgin). The API already stores a language per user and per
/// convert, so the UI language travels with the account.
enum GoYeLanguage {
  en('EN', 'English', 'en', 'NG'),
  yo('Yoruba', 'Yorùbá', 'yo', 'NG'),
  ha('Hausa', 'Hausa', 'ha', 'NG'),
  ig('Igbo', 'Igbo', 'ig', 'NG'),
  fr('French', 'Français', 'fr', 'FR'),
  pcm('Pidgin', 'Pidgin', 'pcm', 'NG');

  const GoYeLanguage(this.apiCode, this.label, this.tag, this.countryTag);

  /// The code the API stores (matches the `LANGUAGES` enum in the backend).
  final String apiCode;

  /// Native label, so the switcher is readable to the person using it.
  final String label;

  /// BCP-47 language subtag, for the translation toolchain and locale files.
  final String tag;

  /// Region used together with [tag] for date and number formatting: the same
  /// words with the same conventions (12/01/2027) everywhere the church works,
  /// which is why it is fixed per language rather than taken from the device.
  final String countryTag;

  /// The full locale for `Intl`/`MaterialApp`, e.g. `yo_NG`.
  String get localeName => '${tag}_$countryTag';

  /// Locale handed to `MaterialApp`.
  ///
  /// Flutter ships Material/Cupertino translations for English and French only.
  /// Yoruba, Hausa, Igbo and Pidgin use the English framework strings (dialog
  /// labels, text-selection tooltips) while every word the app itself draws comes
  /// from [Strings] in that language. Declaring `yo` as the Material locale with
  /// no translation would fall back anyway, so the intent is stated here instead.
  String get materialLocaleTag => this == GoYeLanguage.fr ? 'fr' : 'en';

  /// Reads either the name the API stores (`'Yoruba'`) or the BCP-47 tag a
  /// device locale or a saved preference may carry (`'yo'`, `'fr'`).
  static GoYeLanguage fromApiCode(String? code) {
    final String needle = (code ?? '').trim().toLowerCase();
    if (needle.isEmpty) return GoYeLanguage.en;
    for (final GoYeLanguage language in GoYeLanguage.values) {
      if (language.apiCode.toLowerCase() == needle ||
          language.tag.toLowerCase() == needle ||
          language.localeName.toLowerCase() == needle ||
          language.label.toLowerCase() == needle) {
        return language;
      }
    }
    return GoYeLanguage.en;
  }

  /// Best match for a device locale such as `ha_NG`, `fr_CI` or `en_GB`.
  static GoYeLanguage fromDeviceLocale(Locale? locale) {
    if (locale == null) return GoYeLanguage.en;
    final String lang = locale.languageCode.toLowerCase();
    if (lang == 'yo' || lang == 'ha' || lang == 'ig' || lang == 'fr') {
      return fromApiCode(lang);
    }
    // Nigerian English and Ghanaian/Cameroonian English are the same words for
    // this app; anything else English-speaking also starts in English.
    return GoYeLanguage.en;
  }
}

/// The app's words, in every language it ships in.
///
/// Deliberately a plain table rather than generated ARB files: there is no Dart
/// SDK in the build sandbox and the string set is still moving, so a table that a
/// reviewer can read end-to-end is worth more than a code-generation step nobody
/// can run here. D-19 keeps the ARB migration open for Phase 7, when the wording
/// is final and a translator can work against a file rather than this class.
///
/// **Every key must exist in every language.** [missing] proves it in a test and
/// the fallback to English means a missing translation can never crash a screen —
/// but it is still a bug, so the test asserts the set is complete rather than
/// trusting the fallback.
class Strings {
  const Strings(this.language);

  final GoYeLanguage language;

  /// Keys the app uses, per language.
  static const Map<String, Map<GoYeLanguage, String>> values =
      <String, Map<GoYeLanguage, String>>{
        'tourAdminReportTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The quarterly report',
          GoYeLanguage.yo: 'Ìròyìn ìdámẹ́rìn-ọdún',
          GoYeLanguage.ha: 'Rahoton kwata',
          GoYeLanguage.ig: 'Akwụkwọ nke otu ọnwa atọ',
          GoYeLanguage.fr: 'Le rapport trimestriel',
          GoYeLanguage.pcm: 'Di quarterly report',
        },
        'tourAdminReportBody': <GoYeLanguage, String>{
          GoYeLanguage.en: 'This is where the Directorate reads how the work is going: the quarter\'s decisions, tracts shared and opened, follow-up against its 60% target, and every country and region. Export it as a spreadsheet to take to a meeting.',
          GoYeLanguage.yo: 'Ibí ni Ìgbìmọ̀ Ṣọ́ọ̀ṣì ti ń ka bí iṣẹ́ ṣe ń lọ: ìpinnu àkókò, tirakì, ìtẹ̀lé lórí èròǹgbà 60%, àti gbogbo orílẹ̀-èdè àti agbègbè. Gbé e jáde gẹ́gẹ́ bí ìwé fún ìpàdé.',
          GoYeLanguage.ha: 'Nan ne Darakta ke karanta yadda aikin ke tafiya: shawarwarin kwata, tirakti, bibiya kan manufar 60%, da kowace ƙasa da yanki. Fitar da shi don taro.',
          GoYeLanguage.ig: 'Nke a bụ ebe Directorate na-agụ otú ọrụ si aga: mkpebi nke oge, trakị, nchụso na ebumnuche 60%, na mba na mpaghara niile. Bupụ ya maka nzukọ.',
          GoYeLanguage.fr: 'C\'est ici que la Direction lit l\'état du travail : décisions du trimestre, tracts distribués et ouverts, suivi par rapport à l\'objectif de 60 %, et chaque pays et région. Exportez-le pour une réunion.',
          GoYeLanguage.pcm: 'Na here Directorate dey read how di work dey go: di quarter decisions, tracts, follow-up against di 60% target, and every country and region. Export am for meeting.',
        },

        // ------------------------------------------------ Phase 8.3 — feedback
        'feedback': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Feedback',
          GoYeLanguage.yo: 'Ìdáhùn',
          GoYeLanguage.ha: 'Ra\'ayi',
          GoYeLanguage.ig: 'Nkwughachi',
          GoYeLanguage.fr: 'Retour',
          GoYeLanguage.pcm: 'Feedback',
        },

        'sendFeedback': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Send feedback',
          GoYeLanguage.yo: 'Fi ìdáhùn ránṣẹ́',
          GoYeLanguage.ha: 'Aika ra\'ayi',
          GoYeLanguage.ig: 'Zipu nkwughachi',
          GoYeLanguage.fr: 'Envoyer un avis',
          GoYeLanguage.pcm: 'Send feedback',
        },

        'howCanWeHelp': <GoYeLanguage, String>{
          GoYeLanguage.en: 'What went wrong, or what would help?',
          GoYeLanguage.yo: 'Kí ni kò ṣẹ́, tàbí kí ni yóò ràn ọ́ lọ́wọ́?',
          GoYeLanguage.ha: 'Me ya lalace, ko me zai taimaka?',
          GoYeLanguage.ig: 'Gịnị mebiri, ma ọ bụ gịnị ga-enyere aka?',
          GoYeLanguage.fr: 'Qu\'est-ce qui ne va pas, ou qu\'est-ce qui aiderait ?',
          GoYeLanguage.pcm: 'Wetin spoil, or wetin go help?',
        },

        'feedbackHint': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Describe it in your own words.',
          GoYeLanguage.yo: 'Ṣàpèjúwe rẹ̀ ní ọ̀rọ̀ tirẹ.',
          GoYeLanguage.ha: 'Bayyana shi da kalmominka.',
          GoYeLanguage.ig: 'Kọwaa ya n\'okwu gị.',
          GoYeLanguage.fr: 'Décrivez-le avec vos mots.',
          GoYeLanguage.pcm: 'Talk am with your own word.',
        },

        'feedbackSent': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Thank you — it has been sent to the office.',
          GoYeLanguage.yo: 'Ẹ ṣé — a ti rán an sí ọ́fíìsì.',
          GoYeLanguage.ha: 'Na gode — an aika shi ofis.',
          GoYeLanguage.ig: 'Daalụ — eziterela ya n\'ọfịs.',
          GoYeLanguage.fr: 'Merci — le message est parti au bureau.',
          GoYeLanguage.pcm: 'Thank you — we don send am go office.',
        },

        'feedbackEmptyMessage': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing to send yet.',
          GoYeLanguage.yo: 'Kò sí ohun tí a ó fi ránṣẹ́.',
          GoYeLanguage.ha: 'Babu abin aikawa tukuna.',
          GoYeLanguage.ig: 'Ọ dịghị ihe ị ga-eziga.',
          GoYeLanguage.fr: 'Rien à envoyer pour l\'instant.',
          GoYeLanguage.pcm: 'Nothing to send yet.',
        },

        'feedbackCategory': <GoYeLanguage, String>{
          GoYeLanguage.en: 'What kind of message is it?',
          GoYeLanguage.yo: 'Irú ìdáhùn wo ni?',
          GoYeLanguage.ha: 'Wane irin saƙo ne?',
          GoYeLanguage.ig: 'Olee ụdị ozi ọ bụ?',
          GoYeLanguage.fr: 'Quel type de message ?',
          GoYeLanguage.pcm: 'Wetin kind message be dis?',
        },

        'categoryBug': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Something is broken',
          GoYeLanguage.yo: 'Ohun kan ti bàjẹ́',
          GoYeLanguage.ha: 'Wani abu ya lalace',
          GoYeLanguage.ig: 'Ihe mebiri',
          GoYeLanguage.fr: 'Quelque chose ne marche pas',
          GoYeLanguage.pcm: 'Something spoil',
        },

        'categoryQuestion': <GoYeLanguage, String>{
          GoYeLanguage.en: 'I have a question',
          GoYeLanguage.yo: 'Mo ní ìbéèrè',
          GoYeLanguage.ha: 'Ina da tambaya',
          GoYeLanguage.ig: 'Enwere m ajụjụ',
          GoYeLanguage.fr: 'J\'ai une question',
          GoYeLanguage.pcm: 'I get question',
        },

        'categoryPraise': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Thank you',
          GoYeLanguage.yo: 'Ẹ ṣé',
          GoYeLanguage.ha: 'Na gode',
          GoYeLanguage.ig: 'Daalụ',
          GoYeLanguage.fr: 'Merci',
          GoYeLanguage.pcm: 'Thank you',
        },

        'categoryComplaint': <GoYeLanguage, String>{
          GoYeLanguage.en: 'A complaint',
          GoYeLanguage.yo: 'Ìráhùn',
          GoYeLanguage.ha: 'Koke',
          GoYeLanguage.ig: 'Mkpesa',
          GoYeLanguage.fr: 'Une réclamation',
          GoYeLanguage.pcm: 'Complain',
        },

        'categoryOther': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Something else',
          GoYeLanguage.yo: 'Ohun mìíràn',
          GoYeLanguage.ha: 'Wani abu dabam',
          GoYeLanguage.ig: 'Ihe ọzọ',
          GoYeLanguage.fr: 'Autre chose',
          GoYeLanguage.pcm: 'Another thing',
        },

        'messageInbox': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Feedback inbox',
          GoYeLanguage.yo: 'Àpótí ìdáhùn',
          GoYeLanguage.ha: 'Akwatin ra\'ayi',
          GoYeLanguage.ig: 'Igbe nkwughachi',
          GoYeLanguage.fr: 'Boîte de réception',
          GoYeLanguage.pcm: 'Feedback inbox',
        },

        'messageMine': <GoYeLanguage, String>{
          GoYeLanguage.en: 'My messages',
          GoYeLanguage.yo: 'Àwọn ìdáhùn mi',
          GoYeLanguage.ha: 'Saƙonnina',
          GoYeLanguage.ig: 'Ozi m',
          GoYeLanguage.fr: 'Mes messages',
          GoYeLanguage.pcm: 'My messages',
        },

        'statusNew': <GoYeLanguage, String>{
          GoYeLanguage.en: 'New',
          GoYeLanguage.yo: 'Tuntun',
          GoYeLanguage.ha: 'Sabo',
          GoYeLanguage.ig: 'Ọhụrụ',
          GoYeLanguage.fr: 'Nouveau',
          GoYeLanguage.pcm: 'New',
        },

        'statusInProgress': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Being looked at',
          GoYeLanguage.yo: 'À ń wò ó',
          GoYeLanguage.ha: 'Ana dubawa',
          GoYeLanguage.ig: 'A na-ele ya',
          GoYeLanguage.fr: 'En cours',
          GoYeLanguage.pcm: 'Dem dey look am',
        },

        'statusAnswered': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Answered',
          GoYeLanguage.yo: 'A dá a lóhùn',
          GoYeLanguage.ha: 'An amsa',
          GoYeLanguage.ig: 'Azara ya',
          GoYeLanguage.fr: 'Répondu',
          GoYeLanguage.pcm: 'Answered',
        },

        'statusClosed': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Closed',
          GoYeLanguage.yo: 'Ti pàdé',
          GoYeLanguage.ha: 'An rufe',
          GoYeLanguage.ig: 'Emechiri',
          GoYeLanguage.fr: 'Clos',
          GoYeLanguage.pcm: 'Closed',
        },

        'noMessagesYet': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No messages yet.',
          GoYeLanguage.yo: 'Kò sí ìdáhùn síbẹ̀.',
          GoYeLanguage.ha: 'Babu saƙo tukuna.',
          GoYeLanguage.ig: 'Enweghị ozi ọ bụla.',
          GoYeLanguage.fr: 'Aucun message pour l\'instant.',
          GoYeLanguage.pcm: 'No message yet.',
        },

        'adminReply': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Office reply',
          GoYeLanguage.yo: 'Ìdáhùn ọ́fíìsì',
          GoYeLanguage.ha: 'Amsar ofis',
          GoYeLanguage.ig: 'Azịza ọfịs',
          GoYeLanguage.fr: 'Réponse du bureau',
          GoYeLanguage.pcm: 'Office reply',
        },

        'writeReply': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Write a reply',
          GoYeLanguage.yo: 'Kọ ìdáhùn',
          GoYeLanguage.ha: 'Rubuta amsa',
          GoYeLanguage.ig: 'Dee azịza',
          GoYeLanguage.fr: 'Écrire une réponse',
          GoYeLanguage.pcm: 'Write reply',
        },

        'markAnswered': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Mark answered',
          GoYeLanguage.yo: 'Sàmì sí dáhùn',
          GoYeLanguage.ha: 'Yi alama an amsa',
          GoYeLanguage.ig: 'Kaa akara azara',
          GoYeLanguage.fr: 'Marquer répondu',
          GoYeLanguage.pcm: 'Mark am answered',
        },

        'featureRequests': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Ideas and requests',
          GoYeLanguage.yo: 'Àwọn èrò àti ìbéèrè',
          GoYeLanguage.ha: 'Ra\'ayoyi da buƙatu',
          GoYeLanguage.ig: 'Echiche na arịrịọ',
          GoYeLanguage.fr: 'Idées et demandes',
          GoYeLanguage.pcm: 'Ideas and requests',
        },

        'proposeIdea': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Suggest an idea',
          GoYeLanguage.yo: 'Dábàá èrò',
          GoYeLanguage.ha: 'Ba da shawara',
          GoYeLanguage.ig: 'Tụpụta echiche',
          GoYeLanguage.fr: 'Proposer une idée',
          GoYeLanguage.pcm: 'Suggest idea',
        },

        'ideaTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The idea in one line',
          GoYeLanguage.yo: 'Èrò náà ní ìlà kan',
          GoYeLanguage.ha: 'Ra\'ayin a layi ɗaya',
          GoYeLanguage.ig: 'Echiche ahụ n\'ahịrị',
          GoYeLanguage.fr: 'L\'idée en une ligne',
          GoYeLanguage.pcm: 'Di idea for one line',
        },

        'ideaDetail': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Why would it help?',
          GoYeLanguage.yo: 'Báwo ni yóò ṣe ràn ọ́ lọ́wọ́?',
          GoYeLanguage.ha: 'Me zai taimaka?',
          GoYeLanguage.ig: 'Kedu ka ọ ga-esi nyere aka?',
          GoYeLanguage.fr: 'En quoi aiderait-elle ?',
          GoYeLanguage.pcm: 'Why e go help?',
        },

        'vote': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Vote',
          GoYeLanguage.yo: 'Dìbò',
          GoYeLanguage.ha: 'Zaɓa',
          GoYeLanguage.ig: 'Tụọ vootu',
          GoYeLanguage.fr: 'Voter',
          GoYeLanguage.pcm: 'Vote',
        },

        'voted': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Voted',
          GoYeLanguage.yo: 'Ti dìbò',
          GoYeLanguage.ha: 'An zaɓa',
          GoYeLanguage.ig: 'Atụla vootu',
          GoYeLanguage.fr: 'A voté',
          GoYeLanguage.pcm: 'You vote am',
        },

        'votesCount': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} votes',
          GoYeLanguage.yo: 'Ìdìbò {count}',
          GoYeLanguage.ha: 'Zaɓe {count}',
          GoYeLanguage.ig: 'Vootu {count}',
          GoYeLanguage.fr: '{count} votes',
          GoYeLanguage.pcm: '{count} votes',
        },

        'ideaShippedIn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Arriving in version {version}',
          GoYeLanguage.yo: 'Yóò dé ní ẹ̀yà {version}',
          GoYeLanguage.ha: 'Zai zo a sigar {version}',
          GoYeLanguage.ig: 'Ọ ga-abịa na ụdị {version}',
          GoYeLanguage.fr: 'Arrive en version {version}',
          GoYeLanguage.pcm: 'E go land for version {version}',
        },

        'noIdeasYet': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No ideas yet. Be the first.',
          GoYeLanguage.yo: 'Kò sí èrò síbẹ̀. Jẹ́ àkọ́kọ́.',
          GoYeLanguage.ha: 'Babu ra\'ayi tukuna. Ka zama na farko.',
          GoYeLanguage.ig: 'Enweghị echiche. Bụrụ onye mbụ.',
          GoYeLanguage.fr: 'Aucune idée encore. Soyez le premier.',
          GoYeLanguage.pcm: 'No idea yet. Be di first.',
        },

        'feedbackUnavailable': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Feedback could not be sent. Try again.',
          GoYeLanguage.yo: 'A kò lè fi ìdáhùn ránṣẹ́. Gbìyànjú lẹ́ẹ̀kan sí.',
          GoYeLanguage.ha: 'Ba a iya aika ra\'ayi. Sake gwadawa.',
          GoYeLanguage.ig: 'Enweghị ike izipu nkwughachi. Nwaa ọzọ.',
          GoYeLanguage.fr: 'L\'avis n\'a pas pu être envoyé. Réessayez.',
          GoYeLanguage.pcm: 'Feedback no gree send. Try again.',
        },
        // ------------------------------------------------ Phase 8.1 — KPI report
        'kpiReport': <GoYeLanguage, String>{
          GoYeLanguage.en: 'KPI report',
          GoYeLanguage.yo: 'Ìròyìn KPI',
          GoYeLanguage.ha: 'Rahoton KPI',
          GoYeLanguage.ig: 'Akwụkwọ KPI',
          GoYeLanguage.fr: 'Rapport KPI',
          GoYeLanguage.pcm: 'KPI report',
        },
        'exportReport': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Export report',
          GoYeLanguage.yo: 'Gbé ìròyìn jáde',
          GoYeLanguage.ha: 'Fitar da rahoto',
          GoYeLanguage.ig: 'Bupụ akwụkwọ',
          GoYeLanguage.fr: 'Exporter le rapport',
          GoYeLanguage.pcm: 'Export report',
        },
        'chooseFormat': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Choose a format',
          GoYeLanguage.yo: 'Yan àsàyàn fáìlì',
          GoYeLanguage.ha: 'Zaɓi nau\'i',
          GoYeLanguage.ig: 'Họrọ ụdị',
          GoYeLanguage.fr: 'Choisir un format',
          GoYeLanguage.pcm: 'Pick format',
        },
        'formatPdfForMeeting': <GoYeLanguage, String>{
          GoYeLanguage.en: 'PDF — to print or read in a meeting',
          GoYeLanguage.yo: 'PDF — fún títẹ̀ tàbí kíkà ní ìpàdé',
          GoYeLanguage.ha: 'PDF — don bugawa ko karatu a taro',
          GoYeLanguage.ig: 'PDF — maka ibipụta ma ọ bụ ịgụ na nzukọ',
          GoYeLanguage.fr: 'PDF — à imprimer ou à lire en réunion',
          GoYeLanguage.pcm: 'PDF — to print or read for meeting',
        },
        'formatCsvForNumbers': <GoYeLanguage, String>{
          GoYeLanguage.en: 'CSV — to work with the numbers',
          GoYeLanguage.yo: 'CSV — fún ṣíṣe pẹ̀lú àwọn nọ́mbà',
          GoYeLanguage.ha: 'CSV — don aiki da lambobi',
          GoYeLanguage.ig: 'CSV — maka ịrụ ọrụ na ọnụọgụ',
          GoYeLanguage.fr: 'CSV — pour travailler les chiffres',
          GoYeLanguage.pcm: 'CSV — to work with the numbers',
        },
        'formatExcelForNumbers': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Excel — to work with the numbers',
          GoYeLanguage.yo: 'Excel — fún ṣíṣe pẹ̀lú àwọn nọ́mbà',
          GoYeLanguage.ha: 'Excel — don aiki da lambobi',
          GoYeLanguage.ig: 'Excel — maka ịrụ ọrụ na ọnụọgụ',
          GoYeLanguage.fr: 'Excel — pour travailler les chiffres',
          GoYeLanguage.pcm: 'Excel — to work with the numbers',
        },
        'reportPeriod': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Period',
          GoYeLanguage.yo: 'Àkókò',
          GoYeLanguage.ha: 'Lokaci',
          GoYeLanguage.ig: 'Oge',
          GoYeLanguage.fr: 'Période',
          GoYeLanguage.pcm: 'Period',
        },
        'decisions': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Decisions',
          GoYeLanguage.yo: 'Ìpinnu',
          GoYeLanguage.ha: 'Shawarwari',
          GoYeLanguage.ig: 'Mkpebi',
          GoYeLanguage.fr: 'Décisions',
          GoYeLanguage.pcm: 'Decisions',
        },
        'tractsOpened': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Tracts opened',
          GoYeLanguage.yo: 'Tirakì tí wọ́n ṣí',
          GoYeLanguage.ha: 'Tiraktin da aka buɗe',
          GoYeLanguage.ig: 'Trakị emepere',
          GoYeLanguage.fr: 'Tracts ouverts',
          GoYeLanguage.pcm: 'Tracts wey dem open',
        },
        'contactedWithin24h': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Contacted in 24h',
          GoYeLanguage.yo: 'Ìbáṣepọ̀ ní wákàtí 24',
          GoYeLanguage.ha: 'An tuntuɓi cikin awa 24',
          GoYeLanguage.ig: 'Akpọtụrụ n\'ime awa 24',
          GoYeLanguage.fr: 'Contactés en 24 h',
          GoYeLanguage.pcm: 'Contact within 24h',
        },
        'baptisedWithin6m': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Baptised in 6 months',
          GoYeLanguage.yo: 'Ìrìbọmi ní oṣù 6',
          GoYeLanguage.ha: 'Baftisma cikin wata 6',
          GoYeLanguage.ig: 'Baptizim n\'ime ọnwa 6',
          GoYeLanguage.fr: 'Baptisés en 6 mois',
          GoYeLanguage.pcm: 'Baptised within 6 months',
        },
        'plantedWithin6m': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Planted in 6 months',
          GoYeLanguage.yo: 'Ìgbìn ní oṣù 6',
          GoYeLanguage.ha: 'An dasa cikin wata 6',
          GoYeLanguage.ig: 'Akụnyere n\'ime ọnwa 6',
          GoYeLanguage.fr: 'Plantés en 6 mois',
          GoYeLanguage.pcm: 'Planted within 6 months',
        },
        'neglectedConverts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Neglected converts',
          GoYeLanguage.yo: 'Olùyípadà tí a gbàgbé',
          GoYeLanguage.ha: 'Masu juyowa da aka manta',
          GoYeLanguage.ig: 'Ndị tụgharịrị echefuru',
          GoYeLanguage.fr: 'Convertis négligés',
          GoYeLanguage.pcm: 'Converts wey dem forget',
        },
        'activeSoulWinners': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Active soul-winners',
          GoYeLanguage.yo: 'Apẹja ẹ̀mí aláápọn',
          GoYeLanguage.ha: 'Masu cin ruhi masu aiki',
          GoYeLanguage.ig: 'Ndị na-azọpụta mkpụrụ obi',
          GoYeLanguage.fr: 'Gagneurs actifs',
          GoYeLanguage.pcm: 'Active soul-winners',
        },
        'parishesOnboarded': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Parishes onboarded',
          GoYeLanguage.yo: 'Ìjọ àgbègbè tí ó darapọ̀',
          GoYeLanguage.ha: 'Ikklisiyoyi da suka shiga',
          GoYeLanguage.ig: 'Parish ndị sonyere',
          GoYeLanguage.fr: 'Paroisses intégrées',
          GoYeLanguage.pcm: 'Parish wey join',
        },
        'totalConverts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Total converts',
          GoYeLanguage.yo: 'Àpapọ̀ olùyípadà',
          GoYeLanguage.ha: 'Jimillar masu juyowa',
          GoYeLanguage.ig: 'Mkpokọta ndị tụgharịrị',
          GoYeLanguage.fr: 'Total convertis',
          GoYeLanguage.pcm: 'Total converts',
        },
        'totalMembers': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Total members',
          GoYeLanguage.yo: 'Àpapọ̀ àwọn ọmọ ìjọ',
          GoYeLanguage.ha: 'Jimillar membobi',
          GoYeLanguage.ig: 'Mkpokọta ndị otu',
          GoYeLanguage.fr: 'Total membres',
          GoYeLanguage.pcm: 'Total members',
        },
        'noteDecisionsInPeriod': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Decided in this period',
          GoYeLanguage.yo: 'Tí wọ́n pinnu ní àkókò yìí',
          GoYeLanguage.ha: 'An yanke shawara a wannan lokacin',
          GoYeLanguage.ig: 'Kpebiri n\'oge a',
          GoYeLanguage.fr: 'Décidés sur la période',
          GoYeLanguage.pcm: 'Decide for dis period',
        },
        'noteTractsOpened': <GoYeLanguage, String>{
          GoYeLanguage.en: '{opened} opened',
          GoYeLanguage.yo: '{opened} tí wọ́n ṣí',
          GoYeLanguage.ha: 'An buɗe {opened}',
          GoYeLanguage.ig: 'E mepere {opened}',
          GoYeLanguage.fr: '{opened} ouverts',
          GoYeLanguage.pcm: '{opened} open',
        },
        'noteContactedWindow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Decision day plus the next',
          GoYeLanguage.yo: 'Ọjọ́ ìpinnu àti ọjọ́ kejì',
          GoYeLanguage.ha: 'Ranar shawara da ta gaba',
          GoYeLanguage.ig: 'Ụbọchị mkpebi na nke ọzọ',
          GoYeLanguage.fr: 'Jour de décision et le suivant',
          GoYeLanguage.pcm: 'Decision day plus di next',
        },
        'noteSixMonthWindow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Within six months of deciding',
          GoYeLanguage.yo: 'Nínú oṣù mẹ́fà',
          GoYeLanguage.ha: 'Cikin wata shida',
          GoYeLanguage.ig: 'N\'ime ọnwa isii',
          GoYeLanguage.fr: 'Dans les six mois',
          GoYeLanguage.pcm: 'Inside six months',
        },
        'noteNeglected': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No contact for over a week',
          GoYeLanguage.yo: 'Kò sí ìbáṣepọ̀ fún ọ̀sẹ̀',
          GoYeLanguage.ha: 'Babu tuntuɓi fiye da mako',
          GoYeLanguage.ig: 'Enweghị kọntaktị otu izu',
          GoYeLanguage.fr: 'Sans contact depuis plus d\'une semaine',
          GoYeLanguage.pcm: 'No contact pass one week',
        },
        'noteActiveSoulWinners': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Shared or completed work',
          GoYeLanguage.yo: 'Pín tàbí parí iṣẹ́',
          GoYeLanguage.ha: 'Raba ko kammala aiki',
          GoYeLanguage.ig: 'Kesara ma ọ bụ mechaa ọrụ',
          GoYeLanguage.fr: 'Ont distribué ou terminé',
          GoYeLanguage.pcm: 'Share or finish work',
        },
        'noteParishesTotal': <GoYeLanguage, String>{
          GoYeLanguage.en: 'of {total} parishes',
          GoYeLanguage.yo: 'nínú {total} ìjọ',
          GoYeLanguage.ha: 'daga {total} ikklisiyoyi',
          GoYeLanguage.ig: 'n\'ime parish {total}',
          GoYeLanguage.fr: 'sur {total} paroisses',
          GoYeLanguage.pcm: 'out of {total} parish',
        },
        'noteTarget': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Target {target}% or more',
          GoYeLanguage.yo: 'Èròǹgbà {target}% tàbí jù',
          GoYeLanguage.ha: 'Manufa {target}% ko fiye',
          GoYeLanguage.ig: 'Ebumnuche {target}% ma ọ bụ karịa',
          GoYeLanguage.fr: 'Objectif {target}% ou plus',
          GoYeLanguage.pcm: 'Target {target}% or more',
        },
        'noTarget': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No target set',
          GoYeLanguage.yo: 'Kò sí èròǹgbà',
          GoYeLanguage.ha: 'Babu manufa',
          GoYeLanguage.ig: 'Enweghị ebumnuche',
          GoYeLanguage.fr: 'Aucun objectif',
          GoYeLanguage.pcm: 'No target',
        },
        'targetsExplained': <GoYeLanguage, String>{
          GoYeLanguage.en: 'What the targets mean',
          GoYeLanguage.yo: 'Kí ni èròǹgbà túmọ̀ sí',
          GoYeLanguage.ha: 'Me manufofin ke nufi',
          GoYeLanguage.ig: 'Ihe ebumnuche pụtara',
          GoYeLanguage.fr: 'Ce que signifient les objectifs',
          GoYeLanguage.pcm: 'Wetin di targets mean',
        },
        'followupTargetMet': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The 60% follow-up target was met.',
          GoYeLanguage.yo: 'A ti dé èròǹgbà 60%.',
          GoYeLanguage.ha: 'An cimma manufar 60%.',
          GoYeLanguage.ig: 'E mezuru ebumnuche 60%.',
          GoYeLanguage.fr: 'L\'objectif de 60 % est atteint.',
          GoYeLanguage.pcm: 'Di 60% target don land.',
        },
        'followupTargetNotMet': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The 60% follow-up target was not met.',
          GoYeLanguage.yo: 'A kò tíì dé èròǹgbà 60%.',
          GoYeLanguage.ha: 'Ba a cimma manufar 60% ba.',
          GoYeLanguage.ig: 'E mezughị ebumnuche 60%.',
          GoYeLanguage.fr: 'L\'objectif de 60 % n\'est pas atteint.',
          GoYeLanguage.pcm: 'Di 60% target no land.',
        },
        'byCountryAndRegion': <GoYeLanguage, String>{
          GoYeLanguage.en: 'By country and region',
          GoYeLanguage.yo: 'Gẹ́gẹ́ bí orílẹ̀-èdè àti agbègbè',
          GoYeLanguage.ha: 'Ta ƙasa da yanki',
          GoYeLanguage.ig: 'Site na mba na mpaghara',
          GoYeLanguage.fr: 'Par pays et région',
          GoYeLanguage.pcm: 'By country and region',
        },
        'allCountries': <GoYeLanguage, String>{
          GoYeLanguage.en: 'All countries',
          GoYeLanguage.yo: 'Gbogbo orílẹ̀-èdè',
          GoYeLanguage.ha: 'Duk ƙasashe',
          GoYeLanguage.ig: 'Mba niile',
          GoYeLanguage.fr: 'Tous les pays',
          GoYeLanguage.pcm: 'All di countries',
        },
        'countryOnly': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Report this country only',
          GoYeLanguage.yo: 'Ìròyìn orílẹ̀-èdè yìí nìkan',
          GoYeLanguage.ha: 'Wannan ƙasa kawai',
          GoYeLanguage.ig: 'Naanị mba a',
          GoYeLanguage.fr: 'Ce pays seulement',
          GoYeLanguage.pcm: 'Only dis country',
        },
        'countrySummary': <GoYeLanguage, String>{
          GoYeLanguage.en: '{decisions} decisions · {converts} converts',
          GoYeLanguage.yo: '{decisions} ìpinnu · {converts} olùyípadà',
          GoYeLanguage.ha: '{decisions} shawarwari · {converts} masu juyowa',
          GoYeLanguage.ig: '{decisions} mkpebi · {converts} ndị tụgharịrị',
          GoYeLanguage.fr: '{decisions} décisions · {converts} convertis',
          GoYeLanguage.pcm: '{decisions} decisions · {converts} converts',
        },
        'registeredAtCountry': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Registered at country level',
          GoYeLanguage.yo: 'Ti a forúkọsílẹ̀ ní ipele orílẹ̀-èdè',
          GoYeLanguage.ha: 'An yi rajista a matakin ƙasa',
          GoYeLanguage.ig: 'Edebanyere n\'ọkwa mba',
          GoYeLanguage.fr: 'Enregistré au niveau du pays',
          GoYeLanguage.pcm: 'Register for country level',
        },
        'directSummary': <GoYeLanguage, String>{
          GoYeLanguage.en: '{decisions} decisions · {converts} converts',
          GoYeLanguage.yo: '{decisions} ìpinnu · {converts} olùyípadà',
          GoYeLanguage.ha: '{decisions} shawarwari · {converts} masu juyowa',
          GoYeLanguage.ig: '{decisions} mkpebi · {converts} ndị tụgharịrị',
          GoYeLanguage.fr: '{decisions} décisions · {converts} convertis',
          GoYeLanguage.pcm: '{decisions} decisions · {converts} converts',
        },
        'regionSummary': <GoYeLanguage, String>{
          GoYeLanguage.en: '{decisions} decisions · {converts} converts · {provinces} provinces',
          GoYeLanguage.yo: '{decisions} ìpinnu · {converts} olùyípadà · {provinces} ẹkùn',
          GoYeLanguage.ha: '{decisions} shawarwari · {converts} masu juyowa · {provinces} larduna',
          GoYeLanguage.ig: '{decisions} mkpebi · {converts} ndị tụgharịrị · {provinces} mpaghara',
          GoYeLanguage.fr: '{decisions} décisions · {converts} convertis · {provinces} provinces',
          GoYeLanguage.pcm: '{decisions} decisions · {converts} converts · {provinces} provinces',
        },
        'noRegions': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No regions recorded yet',
          GoYeLanguage.yo: 'Kò sí agbègbè',
          GoYeLanguage.ha: 'Babu yankuna',
          GoYeLanguage.ig: 'Enweghị mpaghara',
          GoYeLanguage.fr: 'Aucune région',
          GoYeLanguage.pcm: 'No region yet',
        },
        'noDataForPeriod': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing recorded for this period.',
          GoYeLanguage.yo: 'Kò sí nǹkan fún àkókò yìí.',
          GoYeLanguage.ha: 'Babu abin da aka rubuta.',
          GoYeLanguage.ig: 'Ọnweghị ihe edere.',
          GoYeLanguage.fr: 'Rien pour cette période.',
          GoYeLanguage.pcm: 'Nothing for dis period.',
        },
        'reportSaved': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Report saved.',
          GoYeLanguage.yo: 'A ti fi ìròyìn pamọ́.',
          GoYeLanguage.ha: 'An ajiye rahoto.',
          GoYeLanguage.ig: 'E chekwara akwụkwọ.',
          GoYeLanguage.fr: 'Rapport enregistré.',
          GoYeLanguage.pcm: 'Report don save.',
        },
        'couldNotLoadReport': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load the report.',
          GoYeLanguage.yo: 'Kò lè gbé ìròyìn wá.',
          GoYeLanguage.ha: 'Ba a iya ɗaukar rahoto.',
          GoYeLanguage.ig: 'Enweghị ike ibute akwụkwọ.',
          GoYeLanguage.fr: 'Impossible de charger le rapport.',
          GoYeLanguage.pcm: 'No fit load di report.',
        },
        'generatedAt': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Generated {when}',
          GoYeLanguage.yo: 'A ṣe é ní {when}',
          GoYeLanguage.ha: 'An yi shi {when}',
          GoYeLanguage.ig: 'Emere ya {when}',
          GoYeLanguage.fr: 'Généré le {when}',
          GoYeLanguage.pcm: 'Generated {when}',
        },
        // ------------------------------------------------------------ shell
        'appName': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Go-Ye',
          GoYeLanguage.yo: 'Go-Ye',
          GoYeLanguage.ha: 'Go-Ye',
          GoYeLanguage.ig: 'Go-Ye',
          GoYeLanguage.fr: 'Go-Ye',
          GoYeLanguage.pcm: 'Go-Ye',
        },
        'signIn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Sign in',
          GoYeLanguage.yo: 'Wọlé',
          GoYeLanguage.ha: 'Shiga',
          GoYeLanguage.ig: 'Banye',
          GoYeLanguage.fr: 'Se connecter',
          GoYeLanguage.pcm: 'Sign in',
        },
        'chooseYourPassword': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Choose your password',
          GoYeLanguage.yo: 'Yan ọ̀rọ̀ ìpamọ́ rẹ',
          GoYeLanguage.ha: 'Zaɓi kalmar sirrinka',
          GoYeLanguage.ig: 'Họrọ paswọọdụ gị',
          GoYeLanguage.fr: 'Choisissez votre mot de passe',
          GoYeLanguage.pcm: 'Pick your password',
        },
        'chooseYourPasswordWhy': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'You were given a password to start with. Choose your own now, '
              'and the one you were given stops working.',
          GoYeLanguage.yo:
              'Wọ́n fún ọ ní ọ̀rọ̀ ìpamọ́ láti bẹ̀rẹ̀. Yan tìrẹ báyìí, '
              'ẹ̀yí tí wọ́n fún ọ kò ní ṣiṣẹ́ mọ́.',
          GoYeLanguage.ha:
              'An ba ka kalmar sirri don farawa. Zaɓi naka yanzu, '
              'wadda aka ba ka ba za ta ƙara aiki ba.',
          GoYeLanguage.ig:
              'E nyere gị paswọọdụ ka ị malite. Họrọ nke gị ugbu a, '
              'nke e nyere gị agaghị arụ ọrụ ọzọ.',
          GoYeLanguage.fr:
              'Un mot de passe vous a été remis pour commencer. Choisissez le '
              'vôtre maintenant ; celui qui vous a été remis cessera de '
              'fonctionner.',
          GoYeLanguage.pcm:
              'Dem give you password to start. Pick your own now, '
              'the one dem give you no go work again.',
        },
        'currentPassword': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The password you were given',
          GoYeLanguage.yo: 'Ọ̀rọ̀ ìpamọ́ tí wọ́n fún ọ',
          GoYeLanguage.ha: 'Kalmar sirrin da aka ba ka',
          GoYeLanguage.ig: 'Paswọọdụ e nyere gị',
          GoYeLanguage.fr: 'Le mot de passe qui vous a été remis',
          GoYeLanguage.pcm: 'The password dem give you',
        },
        'newPassword': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Your new password',
          GoYeLanguage.yo: 'Ọ̀rọ̀ ìpamọ́ tuntun rẹ',
          GoYeLanguage.ha: 'Sabuwar kalmar sirrinka',
          GoYeLanguage.ig: 'Paswọọdụ ọhụrụ gị',
          GoYeLanguage.fr: 'Votre nouveau mot de passe',
          GoYeLanguage.pcm: 'Your new password',
        },
        'confirmPassword': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Type it again',
          GoYeLanguage.yo: 'Tẹ̀ ẹ́ lẹ́ẹ̀kan sí i',
          GoYeLanguage.ha: 'Sake rubuta shi',
          GoYeLanguage.ig: 'Pịnye ya ọzọ',
          GoYeLanguage.fr: 'Saisissez-le à nouveau',
          GoYeLanguage.pcm: 'Type am again',
        },
        'passwordHelper': <GoYeLanguage, String>{
          GoYeLanguage.en: 'At least 12 characters. A short sentence works well.',
          GoYeLanguage.yo: 'Ó kéré tán lẹ́tà 12. Gbólóhùn kúkúrú dára.',
          GoYeLanguage.ha: 'Akalla haruffa 12. Gajerun jimla ya fi.',
          GoYeLanguage.ig: 'Opekarịrị mkpụrụedemede 12. Ahịrịokwu dị mkpụmkpụ dị mma.',
          GoYeLanguage.fr: 'Au moins 12 caractères. Une courte phrase convient.',
          GoYeLanguage.pcm: 'At least 12 letters. Short sentence good.',
        },
        'showPassword': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Show password',
          GoYeLanguage.yo: 'Fi ọ̀rọ̀ ìpamọ́ hàn',
          GoYeLanguage.ha: 'Nuna kalmar sirri',
          GoYeLanguage.ig: 'Gosi paswọọdụ',
          GoYeLanguage.fr: 'Afficher le mot de passe',
          GoYeLanguage.pcm: 'Show password',
        },
        'savePassword': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Save and continue',
          GoYeLanguage.yo: 'Fipamọ́ kí o sì tẹ̀síwájú',
          GoYeLanguage.ha: 'Ajiye sannan ka ci gaba',
          GoYeLanguage.ig: 'Chekwaa ma gaa n\'ihu',
          GoYeLanguage.fr: 'Enregistrer et continuer',
          GoYeLanguage.pcm: 'Save am continue',
        },
        'enterCurrentPassword': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Enter the password you were given.',
          GoYeLanguage.yo: 'Tẹ ọ̀rọ̀ ìpamọ́ tí wọ́n fún ọ.',
          GoYeLanguage.ha: 'Shigar da kalmar sirrin da aka ba ka.',
          GoYeLanguage.ig: 'Tinye paswọọdụ e nyere gị.',
          GoYeLanguage.fr: 'Saisissez le mot de passe qui vous a été remis.',
          GoYeLanguage.pcm: 'Put the password dem give you.',
        },
        'passwordTooShort': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Use at least 12 characters.',
          GoYeLanguage.yo: 'Lo lẹ́tà 12 ó kéré tán.',
          GoYeLanguage.ha: 'Yi amfani da akalla haruffa 12.',
          GoYeLanguage.ig: 'Jiri opekarịrị mkpụrụedemede 12.',
          GoYeLanguage.fr: 'Utilisez au moins 12 caractères.',
          GoYeLanguage.pcm: 'Use at least 12 letters.',
        },
        'passwordsDoNotMatch': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The two passwords are not the same.',
          GoYeLanguage.yo: 'Ọ̀rọ̀ ìpamọ́ méjèèjì kò yẹ.',
          GoYeLanguage.ha: 'Kalmomin sirrin biyu ba ɗaya suke ba.',
          GoYeLanguage.ig: 'Paswọọdụ abụọ a adabaghị.',
          GoYeLanguage.fr: 'Les deux mots de passe ne correspondent pas.',
          GoYeLanguage.pcm: 'The two password no match.',
        },
        'passwordUnchanged': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Choose something different from the password you were given.',
          GoYeLanguage.yo: 'Yan ohun tí ó yàtọ̀ sí ọ̀rọ̀ ìpamọ́ tí wọ́n fún ọ.',
          GoYeLanguage.ha: 'Zaɓi wani abu dabam da kalmar sirrin da aka ba ka.',
          GoYeLanguage.ig: 'Họrọ ihe dị iche na paswọọdụ e nyere gị.',
          GoYeLanguage.fr: 'Choisissez autre chose que le mot de passe remis.',
          GoYeLanguage.pcm: 'Pick something different from the password dem give you.',
        },
        'passwordChanged': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Password saved.',
          GoYeLanguage.yo: 'A ti fi ọ̀rọ̀ ìpamọ́ pamọ́.',
          GoYeLanguage.ha: 'An ajiye kalmar sirri.',
          GoYeLanguage.ig: 'Echekwara paswọọdụ.',
          GoYeLanguage.fr: 'Mot de passe enregistré.',
          GoYeLanguage.pcm: 'Password don save.',
        },
        'updateAvailable': <GoYeLanguage, String>{
          GoYeLanguage.en: 'A newer version of Go-Ye is available.',
          GoYeLanguage.yo: 'Ẹ̀yà tuntun ti Go-Ye wà.',
          GoYeLanguage.ha: 'Akwai sabon sigar Go-Ye.',
          GoYeLanguage.ig: 'Ụdị Go-Ye ọhụrụ dị.',
          GoYeLanguage.fr: 'Une nouvelle version de Go-Ye est disponible.',
          GoYeLanguage.pcm: 'New Go-Ye dey available.',
        },
        'updateNow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Update now',
          GoYeLanguage.yo: 'Ṣe àtúnṣe báyìí',
          GoYeLanguage.ha: 'Sabunta yanzu',
          GoYeLanguage.ig: 'Melite ugbu a',
          GoYeLanguage.fr: 'Mettre à jour',
          GoYeLanguage.pcm: 'Update am now',
        },
        'later': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Later',
          GoYeLanguage.yo: 'Lẹ́yìn náà',
          GoYeLanguage.ha: 'Daga baya',
          GoYeLanguage.ig: 'Mgbe ọzọ',
          GoYeLanguage.fr: 'Plus tard',
          GoYeLanguage.pcm: 'Later',
        },
        'updateRestartToFinish': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Go-Ye will close and reopen when the update finishes.',
          GoYeLanguage.yo:
              'Go-Ye yóò pa, yóò sì tún ṣí nígbà tí àtúnṣe bá parí.',
          GoYeLanguage.ha: 'Go-Ye zai rufe ya sake buɗewa idan an gama sabuntawa.',
          GoYeLanguage.ig: 'Go-Ye ga-emechi ma mepee ọzọ mgbe mmelite gwuchara.',
          GoYeLanguage.fr:
              'Go-Ye va se fermer et se rouvrir à la fin de la mise à jour.',
          GoYeLanguage.pcm: 'Go-Ye go close, e go open again when update finish.',
        },
        'updateFailed': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The update could not be installed. Please try again.',
          GoYeLanguage.yo: 'A kò lè fi àtúnṣe sínú. Jọ̀wọ́ tún gbìyànjú.',
          GoYeLanguage.ha: 'An kasa saka sabuntawa. Don Allah sake gwadawa.',
          GoYeLanguage.ig: 'Enweghị ike itinye mmelite. Biko nwaa ọzọ.',
          GoYeLanguage.fr:
              "La mise à jour n'a pas pu être installée. Veuillez réessayer.",
          GoYeLanguage.pcm: 'Update no gree install. Abeg try again.',
        },
        'updateRequired': <GoYeLanguage, String>{
          GoYeLanguage.en: 'This version is too old to use. Please update to continue.',
          GoYeLanguage.yo:
              'Ẹ̀yà yìí ti gbó jù láti lò. Jọ̀wọ́ ṣe àtúnṣe kí o lè tẹ̀síwájú.',
          GoYeLanguage.ha: 'Wannan sigar ta tsufa. Don Allah sabunta don ci gaba.',
          GoYeLanguage.ig: 'Ụdị a emeela ochie. Biko melite ka ị gaa n\'ihu.',
          GoYeLanguage.fr:
              'Cette version est trop ancienne. Veuillez mettre à jour pour '
              'continuer.',
          GoYeLanguage.pcm: 'This version don old. Abeg update make you continue.',
        },
        'signOut': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Sign out',
          GoYeLanguage.yo: 'Jáde',
          GoYeLanguage.ha: 'Fita',
          GoYeLanguage.ig: 'Pụọ',
          GoYeLanguage.fr: 'Déconnexion',
          GoYeLanguage.pcm: 'Comot',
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
        'phoneLogin': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Phone OTP',
          GoYeLanguage.yo: 'Kóòdù tẹlifóònù',
          GoYeLanguage.ha: 'Lambar waya',
          GoYeLanguage.ig: 'Koodu ekwentị',
          GoYeLanguage.fr: 'Code par téléphone',
          GoYeLanguage.pcm: 'Phone code',
        },
        'adminLogin': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Admin',
          GoYeLanguage.yo: 'Alákóso',
          GoYeLanguage.ha: 'Admin',
          GoYeLanguage.ig: 'Onye nchịkwa',
          GoYeLanguage.fr: 'Admin',
          GoYeLanguage.pcm: 'Admin',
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
        'hierarchy': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Hierarchy',
          GoYeLanguage.yo: 'Ìtòlẹ́sẹẹsẹ',
          GoYeLanguage.ha: 'Tsari',
          GoYeLanguage.ig: 'Nhazi ọkwa',
          GoYeLanguage.fr: 'Hiérarchie',
          GoYeLanguage.pcm: 'Hierarchy',
        },
        'offline': <GoYeLanguage, String>{
          GoYeLanguage.en: 'You are offline — changes are saved on this device.',
          GoYeLanguage.yo: 'O kò ní íńtánẹ́ẹ̀tì — a ti fi àwọn àyípadà pamọ́.',
          GoYeLanguage.ha: 'Ba ka da intanet — an ajiye canje-canje a wayar.',
          GoYeLanguage.ig: 'Ị nọghị na intanet — echekwara mgbanwe na ngwaọrụ a.',
          GoYeLanguage.fr: 'Hors ligne — les modifications sont enregistrées.',
          GoYeLanguage.pcm: 'You no get network — we save am for your phone.',
        },
        'offlineShort': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Offline',
          GoYeLanguage.yo: 'Kò sí íńtánẹ́ẹ̀tì',
          GoYeLanguage.ha: 'Babu intanet',
          GoYeLanguage.ig: 'Enweghị intanet',
          GoYeLanguage.fr: 'Hors ligne',
          GoYeLanguage.pcm: 'No network',
        },
        'syncing': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Syncing {count}…',
          GoYeLanguage.yo: 'Ń ṣe ìsopọ̀ {count}…',
          GoYeLanguage.ha: 'Ana daidaita {count}…',
          GoYeLanguage.ig: 'Na-emekọrịta {count}…',
          GoYeLanguage.fr: 'Synchronisation de {count}…',
          GoYeLanguage.pcm: 'Dey sync {count}…',
        },
        'synced': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Synced',
          GoYeLanguage.yo: 'Ó ti ṣe ìsopọ̀',
          GoYeLanguage.ha: 'An daidaita',
          GoYeLanguage.ig: 'Emegharịala',
          GoYeLanguage.fr: 'Synchronisé',
          GoYeLanguage.pcm: 'Sync don finish',
        },
        'pendingSync': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} to sync',
          GoYeLanguage.yo: '{count} láti ṣe ìsopọ̀',
          GoYeLanguage.ha: '{count} da za a daidaita',
          GoYeLanguage.ig: '{count} ka emekọrịta',
          GoYeLanguage.fr: '{count} à synchroniser',
          GoYeLanguage.pcm: '{count} remain to sync',
        },
        'syncFailed': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} change(s) could not be saved',
          GoYeLanguage.yo: 'A kò lè fi àyípadà {count} pamọ́',
          GoYeLanguage.ha: 'An kasa ajiye canji {count}',
          GoYeLanguage.ig: 'Enweghị ike ichekwa mgbanwe {count}',
          GoYeLanguage.fr: '{count} modification(s) n’ont pas pu être enregistrées',
          GoYeLanguage.pcm: 'We no fit save {count} change(s)',
        },
        'syncPartial': <GoYeLanguage, String>{
          GoYeLanguage.en: '{saved} saved, {waiting} still waiting',
          GoYeLanguage.yo: 'A fi {saved} pamọ́, {waiting} ṣì ń dúró',
          GoYeLanguage.ha: 'An ajiye {saved}, {waiting} suna jira',
          GoYeLanguage.ig: 'Echekwara {saved}, {waiting} ka na-eche',
          GoYeLanguage.fr: '{saved} enregistré(s), {waiting} en attente',
          GoYeLanguage.pcm: 'We save {saved}, {waiting} still dey wait',
        },
        'syncWaitingRetry': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} waiting — retrying in {in}',
          GoYeLanguage.yo: '{count} ń dúró — a ó tún gbìyànjú ní {in}',
          GoYeLanguage.ha: '{count} suna jira — za a sake gwadawa cikin {in}',
          GoYeLanguage.ig: '{count} na-eche — a ga-anwale ọzọ n’ime {in}',
          GoYeLanguage.fr: '{count} en attente — nouvel essai dans {in}',
          GoYeLanguage.pcm: '{count} dey wait — we go try again in {in}',
        },
        'syncWaiting': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} change(s) waiting to sync',
          GoYeLanguage.yo: 'Àyípadà {count} ń dúró fún ìsopọ̀',
          GoYeLanguage.ha: 'Canji {count} suna jiran daidaitawa',
          GoYeLanguage.ig: 'Mgbanwe {count} na-eche mmekọrịta',
          GoYeLanguage.fr: '{count} modification(s) en attente de synchronisation',
          GoYeLanguage.pcm: '{count} change(s) dey wait to sync',
        },
        'syncAllDone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'All changes synced',
          GoYeLanguage.yo: 'Gbogbo àyípadà ti ṣe ìsopọ̀',
          GoYeLanguage.ha: 'An daidaita duk canje-canje',
          GoYeLanguage.ig: 'Emegharịala mgbanwe niile',
          GoYeLanguage.fr: 'Toutes les modifications sont synchronisées',
          GoYeLanguage.pcm: 'All the changes don sync',
        },
        'minutesShort': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} min',
          GoYeLanguage.yo: '{count} ìṣẹ́jú',
          GoYeLanguage.ha: '{count} minti',
          GoYeLanguage.ig: '{count} nkeji',
          GoYeLanguage.fr: '{count} min',
          GoYeLanguage.pcm: '{count} min',
        },
        'secondsShort': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} s',
          GoYeLanguage.yo: '{count} ìṣẹ́jú àáyá',
          GoYeLanguage.ha: '{count} s',
          GoYeLanguage.ig: '{count} s',
          GoYeLanguage.fr: '{count} s',
          GoYeLanguage.pcm: '{count} s',
        },
        'savedOnDevice': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Changes are saved on this device first.',
          GoYeLanguage.yo: 'Àwọn àyípadà wà lórí ẹ̀rọ yìí kọ́kọ́.',
          GoYeLanguage.ha: 'Canje-canje suna ajiye a wayar nan farko.',
          GoYeLanguage.ig: 'A na-ebu ụzọ chekwaa mgbanwe na ngwaọrụ a.',
          GoYeLanguage.fr: "Les modifications sont d'abord enregistrées ici.",
          GoYeLanguage.pcm: 'We dey save changes for this device first.',
        },
        'pendingBadge': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Saved on this device — waiting to sync',
          GoYeLanguage.yo: 'A ti fi pamọ́ — ń dúró fún ìsopọ̀',
          GoYeLanguage.ha: 'An ajiye — ana jiran daidaitawa',
          GoYeLanguage.ig: 'Echekwara — na-eche mmekọrịta',
          GoYeLanguage.fr: 'Enregistré — en attente de synchronisation',
          GoYeLanguage.pcm: 'We save am — dey wait for sync',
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
        'global': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Global',
          GoYeLanguage.yo: 'Káríayé',
          GoYeLanguage.ha: 'Duniya',
          GoYeLanguage.ig: 'Uwa niile',
          GoYeLanguage.fr: 'Global',
          GoYeLanguage.pcm: 'Global',
        },
        'admin': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Admin',
          GoYeLanguage.yo: 'Alákóso',
          GoYeLanguage.ha: 'Admin',
          GoYeLanguage.ig: 'Onye nchịkwa',
          GoYeLanguage.fr: 'Admin',
          GoYeLanguage.pcm: 'Admin',
        },
        'cancel': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Cancel',
          GoYeLanguage.yo: 'Fagilé',
          GoYeLanguage.ha: 'Soke',
          GoYeLanguage.ig: 'Kagbuo',
          GoYeLanguage.fr: 'Annuler',
          GoYeLanguage.pcm: 'Cancel',
        },
        'back': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Back',
          GoYeLanguage.yo: 'Padà',
          GoYeLanguage.ha: 'Koma',
          GoYeLanguage.ig: 'Laghachi',
          GoYeLanguage.fr: 'Retour',
          GoYeLanguage.pcm: 'Go back',
        },
        'close': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Close',
          GoYeLanguage.yo: 'Pa',
          GoYeLanguage.ha: 'Rufe',
          GoYeLanguage.ig: 'Mechie',
          GoYeLanguage.fr: 'Fermer',
          GoYeLanguage.pcm: 'Close',
        },
        'refresh': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Refresh',
          GoYeLanguage.yo: 'Sọ di tuntun',
          GoYeLanguage.ha: 'Sabunta',
          GoYeLanguage.ig: 'Nweta ọhụrụ',
          GoYeLanguage.fr: 'Rafraîchir',
          GoYeLanguage.pcm: 'Refresh',
        },
        'notFound': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That screen does not exist on this device.',
          GoYeLanguage.yo: 'Ojú-ìwé yẹn kò sí lórí ẹ̀rọ yìí.',
          GoYeLanguage.ha: 'Wannan shafi ba ya wanzu a wannan na’ura.',
          GoYeLanguage.ig: 'Ihu akwụkwọ a adịghị na ngwaọrụ a.',
          GoYeLanguage.fr: 'Cet écran n’existe pas sur cet appareil.',
          GoYeLanguage.pcm: 'That screen no dey inside this device.',
        },
        'backToDashboard': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Back to the dashboard',
          GoYeLanguage.yo: 'Padà sí pátákó ìṣàkóso',
          GoYeLanguage.ha: 'Koma dashbod',
          GoYeLanguage.ig: 'Laghachi na dashboọdụ',
          GoYeLanguage.fr: 'Retour au tableau de bord',
          GoYeLanguage.pcm: 'Go back to dashboard',
        },
        'error_invalid_credentials': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That email and password do not match.',
          GoYeLanguage.yo: 'Email àti ọ̀rọ̀ ìkọ̀kọ̀ yẹn kò bára mu.',
          GoYeLanguage.ha: 'Imel da kalmar sirri ba su dace ba.',
          GoYeLanguage.ig: 'Email na okwuntụghe ahụ adabaghị.',
          GoYeLanguage.fr: 'Cet e-mail et ce mot de passe ne correspondent pas.',
          GoYeLanguage.pcm: 'That email and password no match.',
        },
        'error_account_locked': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Too many wrong attempts. The account is locked for a short while.',
          GoYeLanguage.yo: 'Ìgbìyànjú aṣiṣe pọ̀ jù. A ti tì àkọsílẹ̀ náà fún ìgbà díẹ̀.',
          GoYeLanguage.ha: 'Ƙoƙari kuskure da yawa. An kulle asusun na ɗan lokaci.',
          GoYeLanguage.ig: 'Mgbalị ọjọọ karịrị akarị. E mechiri akaụntụ ahụ nwa oge.',
          GoYeLanguage.fr: 'Trop de tentatives erronées. Le compte est bloqué un moment.',
          GoYeLanguage.pcm: 'Too many wrong attempts. We lock the account small time.',
        },
        'error_invalid_code': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That code is not correct.',
          GoYeLanguage.yo: 'Kóòdù yẹn kò tọ́.',
          GoYeLanguage.ha: 'Wannan lambar ba daidai ba ce.',
          GoYeLanguage.ig: 'Koodu ahụ ezighi ezi.',
          GoYeLanguage.fr: 'Ce code est incorrect.',
          GoYeLanguage.pcm: 'That code no correct.',
        },
        'error_code_expired': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That code has expired. Ask for a new one.',
          GoYeLanguage.yo: 'Kóòdù yẹn ti kọjá àkókò. Béèrè fún tuntun.',
          GoYeLanguage.ha: 'Wannan lambar ta ƙare. Nemi sabuwa.',
          GoYeLanguage.ig: 'Koodu ahụ agwụla. Rịọ nke ọhụrụ.',
          GoYeLanguage.fr: 'Ce code a expiré. Demandez-en un nouveau.',
          GoYeLanguage.pcm: 'That code don expire. Ask for new one.',
        },
        'error_no_account_for_number': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No account uses this phone number. Ask your leader to add you.',
          GoYeLanguage.yo: 'Kò sí àkọsílẹ̀ tí ó ń lo nọ́mbà yìí. Béèrè lọ́wọ́ aṣáájú rẹ.',
          GoYeLanguage.ha: 'Babu asusu da ke amfani da wannan lambar. Nemi shugabanka ya ƙara ka.',
          GoYeLanguage.ig: 'Ọnweghị akaụntụ na-eji nọmba a. Rịọ onye ndu gị ka ọ tinye gị.',
          GoYeLanguage.fr: 'Aucun compte n’utilise ce numéro. Demandez à votre responsable de vous ajouter.',
          GoYeLanguage.pcm: 'No account dey use this phone number. Ask your leader to add you.',
        },
        'error_session_expired': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Your session ended. Please sign in again.',
          GoYeLanguage.yo: 'Àkókò rẹ ti parí. Jọ̀wọ́ wọlé lẹ́ẹ̀kan sí.',
          GoYeLanguage.ha: 'Zamanka ya ƙare. Don Allah sake shiga.',
          GoYeLanguage.ig: 'Oge gị agwụla. Biko banye ọzọ.',
          GoYeLanguage.fr: 'Votre session a expiré. Reconnectez-vous.',
          GoYeLanguage.pcm: 'Your session don finish. Abeg sign in again.',
        },
        'error_not_signed_in': <GoYeLanguage, String>{
          GoYeLanguage.en: 'You need to sign in first.',
          GoYeLanguage.yo: 'O nílò láti wọlé kọ́kọ́.',
          GoYeLanguage.ha: 'Dole ka fara shiga.',
          GoYeLanguage.ig: 'Ị ga-ebu ụzọ banye.',
          GoYeLanguage.fr: 'Vous devez d’abord vous connecter.',
          GoYeLanguage.pcm: 'You need to sign in first.',
        },
        'error_outside_scope': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That record belongs to another unit, so it is read-only for you.',
          GoYeLanguage.yo: 'Ẹ̀ka mìíràn ni àkọsílẹ̀ yẹn, nítorí náà ìwọ kò lè yí i padà.',
          GoYeLanguage.ha: 'Wannan rikodin na wani rukuni ne, don haka karatu kawai za ka iya.',
          GoYeLanguage.ig: 'Ndekọ ahụ bụ nke ngalaba ọzọ, yabụ ị gaghị agbanwe ya.',
          GoYeLanguage.fr: 'Cette fiche appartient à une autre unité : lecture seule pour vous.',
          GoYeLanguage.pcm: 'That record belong to another unit, so you no fit change am.',
        },
        'error_role_not_allowed': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Your role does not allow this action.',
          GoYeLanguage.yo: 'Ipò rẹ kò gbà ìgbésẹ̀ yìí.',
          GoYeLanguage.ha: 'Matsayinka bai yarda da wannan aikin ba.',
          GoYeLanguage.ig: 'Ọkwa gị ekweghị omume a.',
          GoYeLanguage.fr: 'Votre rôle ne permet pas cette action.',
          GoYeLanguage.pcm: 'Your role no allow this one.',
        },
        'error_validation_failed': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Some of the details are not valid. Check the form and try again.',
          GoYeLanguage.yo: 'Àwọn àlàyé kan kò tọ́. Ṣàyẹ̀wò fọ́ọ̀mù náà kí o tún gbìyànjú.',
          GoYeLanguage.ha: 'Wasu bayanan ba daidai ba ne. Duba fom ɗin ka sake gwadawa.',
          GoYeLanguage.ig: 'Ụfọdụ nkọwa ezighi ezi. Lelee fọm ahụ ma nwaa ọzọ.',
          GoYeLanguage.fr: 'Certaines informations sont invalides. Vérifiez le formulaire.',
          GoYeLanguage.pcm: 'Some of the details no correct. Check the form and try again.',
        },
        'error_name_too_short': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That is too short.',
          GoYeLanguage.yo: 'Ó kúrú jù.',
          GoYeLanguage.ha: 'Wannan ya yi gajere.',
          GoYeLanguage.ig: 'Nke a dị mkpụmkpụ.',
          GoYeLanguage.fr: 'C’est trop court.',
          GoYeLanguage.pcm: 'That one too short.',
        },
        'error_invalid_phone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That phone number does not look right.',
          GoYeLanguage.yo: 'Nọ́mbà tẹlifóònù yẹn kò dára.',
          GoYeLanguage.ha: 'Wannan lambar wayar ba ta yi daidai ba.',
          GoYeLanguage.ig: 'Nọmba ekwentị ahụ adịghị mma.',
          GoYeLanguage.fr: 'Ce numéro de téléphone semble incorrect.',
          GoYeLanguage.pcm: 'That phone number no correct.',
        },
        'error_invalid_email': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That email address does not look right.',
          GoYeLanguage.yo: 'Adrẹ́sì ímeèlì yẹn kò dára.',
          GoYeLanguage.ha: 'Wannan adireshin imel ba ya yi daidai ba.',
          GoYeLanguage.ig: 'Adreesị email ahụ adịghị mma.',
          GoYeLanguage.fr: 'Cette adresse e-mail semble incorrecte.',
          GoYeLanguage.pcm: 'That email address no correct.',
        },
        'error_invalid_uuid': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That reference is not valid.',
          GoYeLanguage.yo: 'Ìtọ́kasí yẹn kò tọ́.',
          GoYeLanguage.ha: 'Wannan nuni bai daidai ba.',
          GoYeLanguage.ig: 'Ntụaka ahụ ezighi ezi.',
          GoYeLanguage.fr: 'Cette référence est invalide.',
          GoYeLanguage.pcm: 'That reference no correct.',
        },
        'error_consent_required': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The person must agree before we store their details.',
          GoYeLanguage.yo: 'Ẹni náà gbọ́dọ̀ gbà kí a tó fi àlàyé rẹ̀ pamọ́.',
          GoYeLanguage.ha: 'Dole mutumin ya amince kafin mu adana bayanansa.',
          GoYeLanguage.ig: 'Onye ahụ ga-ekwenye tupu anyị echekwa nkọwa ya.',
          GoYeLanguage.fr: 'La personne doit accepter avant l’enregistrement.',
          GoYeLanguage.pcm: 'Person must agree before we keep im details.',
        },
        'error_unit_required': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Choose the unit first.',
          GoYeLanguage.yo: 'Yan ẹ̀ka náà kọ́kọ́.',
          GoYeLanguage.ha: 'Zaɓi rukuni da farko.',
          GoYeLanguage.ig: 'Họrọ ngalaba na mbụ.',
          GoYeLanguage.fr: 'Choisissez d’abord l’unité.',
          GoYeLanguage.pcm: 'Choose the unit first.',
        },
        'error_field_required': <GoYeLanguage, String>{
          GoYeLanguage.en: 'A required detail is missing.',
          GoYeLanguage.yo: 'Àlàyé pàtàkì kan kù.',
          GoYeLanguage.ha: 'Wani bayani da ake buƙata ya ɓace.',
          GoYeLanguage.ig: 'Otu nkọwa achọrọ apụghị.',
          GoYeLanguage.fr: 'Une information obligatoire manque.',
          GoYeLanguage.pcm: 'One important detail no dey.',
        },
        'error_not_found': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That record could not be found. It may have been removed.',
          GoYeLanguage.yo: 'A kò rí àkọsílẹ̀ yẹn. Ó lè ti wà ní àsìkò yìí.',
          GoYeLanguage.ha: 'Ba a sami wannan rikodin ba. Wataƙila an cire shi.',
          GoYeLanguage.ig: 'Ahụghị ndekọ ahụ. O nwere ike e wepụrụ ya.',
          GoYeLanguage.fr: 'Fiche introuvable. Elle a peut-être été supprimée.',
          GoYeLanguage.pcm: 'We no see that record. Maybe dem remove am.',
        },
        'error_duplicate_value': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Somebody already has that value.',
          GoYeLanguage.yo: 'Ẹnìkan ti ní iye yẹn.',
          GoYeLanguage.ha: 'Wani yana da wannan darajar.',
          GoYeLanguage.ig: 'Mmadu nwere uru a.',
          GoYeLanguage.fr: 'Quelqu’un possède déjà cette valeur.',
          GoYeLanguage.pcm: 'Somebody don get that one already.',
        },
        'error_already_removed': <GoYeLanguage, String>{
          GoYeLanguage.en: 'This person’s data has already been removed.',
          GoYeLanguage.yo: 'A ti yọ dátà ẹni yìí kúrò tẹ́lẹ̀.',
          GoYeLanguage.ha: 'An riga an cire bayanan wannan mutumin.',
          GoYeLanguage.ig: 'Ewepụlarị data onye a.',
          GoYeLanguage.fr: 'Les données de cette personne ont déjà été supprimées.',
          GoYeLanguage.pcm: 'We don remove this person data already.',
        },
        'error_unknown_entity': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That kind of record is not one we store.',
          GoYeLanguage.yo: 'Irú àkọsílẹ̀ yẹn kì í ṣe èyí tí a ń tọ́jú.',
          GoYeLanguage.ha: 'Irin wannan rikodin ba ɗaya daga abin da muke adanawa ba ne.',
          GoYeLanguage.ig: 'Ụdị ndekọ ahụ abụghị nke anyị na-echekwa.',
          GoYeLanguage.fr: 'Ce type de fiche n’est pas stocké.',
          GoYeLanguage.pcm: 'That kind of record no be one we keep.',
        },
        'error_cap_reached': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The monthly message limit is used up. It resets next month.',
          GoYeLanguage.yo: 'Ìpín ìfiránṣẹ́ oṣù ti tán. Yóò padà lóṣù tó ń bọ̀.',
          GoYeLanguage.ha: 'Iyakar saƙon wata ta ƙare. Za ta sake a wata mai zuwa.',
          GoYeLanguage.ig: 'Oke ozi ọnwa agwụla. Ọ ga-amalite ọzọ ọnwa na-abịa.',
          GoYeLanguage.fr: 'Le plafond mensuel de messages est atteint. Réinitialisation le mois prochain.',
          GoYeLanguage.pcm: 'The message limit for this month don finish. E go reset next month.',
        },
        'error_vendor_refused': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The network refused the message. Try again shortly.',
          GoYeLanguage.yo: 'Nẹ́tíwọ́kì kọ̀ ìfiránṣẹ́ náà. Tún gbìyànjú lẹ́ẹ̀kan sí.',
          GoYeLanguage.ha: 'Cibiyar sadarwa ta ƙi saƙon. Sake gwadawa nan ba da jimawa ba.',
          GoYeLanguage.ig: 'Netwọk jụrụ ozi ahụ. Nwaa ọzọ n’oge adịghị anya.',
          GoYeLanguage.fr: 'Le réseau a refusé le message. Réessayez bientôt.',
          GoYeLanguage.pcm: 'The network refuse the message. Try again small time.',
        },
        'error_channel_not_configured': <GoYeLanguage, String>{
          GoYeLanguage.en: 'That channel has no provider configured yet.',
          GoYeLanguage.yo: 'Kò tíì ṣètò olùpèsè fún ọ̀nà yẹn.',
          GoYeLanguage.ha: 'Ba a daidaita mai bayarwa ga wannan tasha ba tukuna.',
          GoYeLanguage.ig: 'Edoboghị onye na-enye maka ọwa a.',
          GoYeLanguage.fr: 'Aucun fournisseur n’est configuré pour ce canal.',
          GoYeLanguage.pcm: 'We never set provider for that channel.',
        },
        'error_conflict_recorded': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Somebody else changed this while you were offline. Your version is kept and theirs is saved.',
          GoYeLanguage.yo: 'Ẹlòmíì yí èyí padà nígbà tí o wà ní òǹtẹ̀ẹ́. A pa tìrẹ mọ́, a sì fi tìrẹ̀ pamọ́.',
          GoYeLanguage.ha: 'Wani ya canza wannan lokacin da ba ka da intanet. An ajiye naka, an kuma ajiye nasa.',
          GoYeLanguage.ig: 'Onye ọzọ gbanwere nke a mgbe ị nọghị n’intanet. Echekwara nke gị, echekwakwara nke ya.',
          GoYeLanguage.fr: 'Quelqu’un a modifié cette fiche pendant votre absence. Votre version est conservée, la leur est enregistrée.',
          GoYeLanguage.pcm: 'Somebody change am when you no get network. We keep your own, we save their own too.',
        },
        'error_database_unavailable': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The server cannot reach its database right now. Try again shortly.',
          GoYeLanguage.yo: 'Àpèsè kò lè dé databésì rẹ̀ ní báyìí. Tún gbìyànjú.',
          GoYeLanguage.ha: 'Sabar ba za ta iya isa database ɗinta yanzu ba. Sake gwadawa.',
          GoYeLanguage.ig: 'Sava enweghị ike iru nchekwa data ya ugbu a. Nwaa ọzọ.',
          GoYeLanguage.fr: 'Le serveur ne peut pas joindre sa base pour l’instant. Réessayez bientôt.',
          GoYeLanguage.pcm: 'Server no fit reach im database now. Try again small time.',
        },
        'error_internal_error': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Something went wrong on our side. Nothing you entered was lost.',
          GoYeLanguage.yo: 'Nǹkan kan ṣẹlẹ̀ ní ẹ̀gbẹ́ wa. Kò sí ohun tí o tẹ̀ tí ó sọnù.',
          GoYeLanguage.ha: 'Wani abu ya faru a wajenmu. Babu abin da ka shigar da ya ɓace.',
          GoYeLanguage.ig: 'Ihe mere n’akụkụ anyị. Ọnweghị ihe i tinyere funahụrụ.',
          GoYeLanguage.fr: 'Une erreur est survenue de notre côté. Rien de votre saisie n’est perdu.',
          GoYeLanguage.pcm: 'Something happen for our side. Nothing wey you enter lost.',
        },
        'retry': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Try again',
          GoYeLanguage.yo: 'Tún gbìyànjú',
          GoYeLanguage.ha: 'Sake gwadawa',
          GoYeLanguage.ig: 'Nwaa ọzọ',
          GoYeLanguage.fr: 'Réessayer',
          GoYeLanguage.pcm: 'Try again',
        },
        'enterFullName': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Enter the person’s full name.',
          GoYeLanguage.yo: 'Tẹ orúkọ kíkún ẹni náà.',
          GoYeLanguage.ha: 'Shigar da cikakken sunan mutumin.',
          GoYeLanguage.ig: 'Tinye aha zuru oke nke onye ahụ.',
          GoYeLanguage.fr: 'Saisissez le nom complet de la personne.',
          GoYeLanguage.pcm: 'Put the person full name.',
        },
        'consentRequiredToStore': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Consent is required before we store anyone’s details (NDPR/GDPR).',
          GoYeLanguage.yo:
              'A gbọ́dọ̀ gba àṣẹ kí a tó fi àlàyé ẹnikẹ́ni pamọ́ (NDPR/GDPR).',
          GoYeLanguage.ha:
              'Ana buƙatar izini kafin mu adana bayanan kowa (NDPR/GDPR).',
          GoYeLanguage.ig:
              'Achọrọ nkwenye tupu anyị echekwa nkọwa onye ọ bụla (NDPR/GDPR).',
          GoYeLanguage.fr:
              'Le consentement est requis avant d’enregistrer les données d’une personne (NDPR/RGPD).',
          GoYeLanguage.pcm:
              'Person must agree before we keep anybody details (NDPR/GDPR).',
        },
        'chooseUnitForConvert': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Choose the unit this convert belongs to.',
          GoYeLanguage.yo: 'Yan ẹ̀ka tí olùyípadà yìí í ṣe.',
          GoYeLanguage.ha: 'Zaɓi rukunin da wannan sabon ya ke ciki.',
          GoYeLanguage.ig: 'Họrọ ngalaba onye a tụgharịrị nọ.',
          GoYeLanguage.fr: 'Choisissez l’unité de ce nouveau converti.',
          GoYeLanguage.pcm: 'Choose the unit wey this new person belong to.',
        },
        'scopeAdmin': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Every country, region, province, zone, area and parish — tap a country to drill in.',
          GoYeLanguage.yo:
              'Gbogbo orílẹ̀-èdè, ẹ̀kùn, agbègbè, àgbègbè kékeré àti ìjọ — tẹ orílẹ̀-èdè kan láti wọ inú.',
          GoYeLanguage.ha:
              'Kowace ƙasa, yanki, lardi, shiyya, yanki da Ikilisiya — danna ƙasa don shiga.',
          GoYeLanguage.ig:
              'Mba ọ bụla, mpaghara, ógbè, mpaghara nta na parish — pịa mba ịbanye.',
          GoYeLanguage.fr:
              'Chaque pays, région, province, zone et paroisse — touchez un pays pour explorer.',
          GoYeLanguage.pcm:
              'Every country, region, area and parish — tap one country go inside.',
        },
        'scopeLeader': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Your unit and everything beneath it — never a sibling or a parent.',
          GoYeLanguage.yo:
              'Ẹ̀ka rẹ àti gbogbo ohun tó wà nísàlẹ̀ rẹ̀ — kì í ṣe ẹ̀ka ẹlẹ́gbẹ́ tàbí òbí.',
          GoYeLanguage.ha:
              'Rukuninka da duk abin da ke ƙasa — ba wani ɗan’uwa ba, ba iyaye ba.',
          GoYeLanguage.ig:
              'Ngalaba gị na ihe niile dị n’okpuru ya — ọ bụghị nke ibe ma ọ bụ nke nne na nna.',
          GoYeLanguage.fr:
              'Votre unité et tout ce qui se trouve en dessous — jamais une unité sœur ni une unité parente.',
          GoYeLanguage.pcm:
              'Your unit and everything under am — no be another person own or bigger one.',
        },
        'levelCountries': <GoYeLanguage, String>{
          GoYeLanguage.en: 'countries',
          GoYeLanguage.yo: 'àwọn orílẹ̀-èdè',
          GoYeLanguage.ha: 'ƙasashe',
          GoYeLanguage.ig: 'mba',
          GoYeLanguage.fr: 'pays',
          GoYeLanguage.pcm: 'countries',
        },
        'levelRegions': <GoYeLanguage, String>{
          GoYeLanguage.en: 'regions',
          GoYeLanguage.yo: 'àwọn ẹ̀kùn',
          GoYeLanguage.ha: 'yankuna',
          GoYeLanguage.ig: 'mpaghara',
          GoYeLanguage.fr: 'régions',
          GoYeLanguage.pcm: 'regions',
        },
        'levelProvinces': <GoYeLanguage, String>{
          GoYeLanguage.en: 'provinces',
          GoYeLanguage.yo: 'àwọn agbègbè',
          GoYeLanguage.ha: 'larduna',
          GoYeLanguage.ig: 'ógbè',
          GoYeLanguage.fr: 'provinces',
          GoYeLanguage.pcm: 'provinces',
        },
        'levelZones': <GoYeLanguage, String>{
          GoYeLanguage.en: 'zones',
          GoYeLanguage.yo: 'àwọn àgbègbè kékeré',
          GoYeLanguage.ha: 'shiyyoyi',
          GoYeLanguage.ig: 'mpaghara nta',
          GoYeLanguage.fr: 'zones',
          GoYeLanguage.pcm: 'zones',
        },
        'levelAreas': <GoYeLanguage, String>{
          GoYeLanguage.en: 'areas',
          GoYeLanguage.yo: 'àwọn ẹkùn kékeré',
          GoYeLanguage.ha: 'yankuna ƙananan',
          GoYeLanguage.ig: 'obere mpaghara',
          GoYeLanguage.fr: 'secteurs',
          GoYeLanguage.pcm: 'areas',
        },
        'levelParishes': <GoYeLanguage, String>{
          GoYeLanguage.en: 'parishes',
          GoYeLanguage.yo: 'àwọn ìjọ',
          GoYeLanguage.ha: 'Ikilisiyoyi',
          GoYeLanguage.ig: 'parish',
          GoYeLanguage.fr: 'paroisses',
          GoYeLanguage.pcm: 'parish',
        },
        'levelUnits': <GoYeLanguage, String>{
          GoYeLanguage.en: 'units',
          GoYeLanguage.yo: 'àwọn ẹ̀ka',
          GoYeLanguage.ha: 'rukunan',
          GoYeLanguage.ig: 'ngalaba',
          GoYeLanguage.fr: 'unités',
          GoYeLanguage.pcm: 'units',
        },
        'showInFolder': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Show in folder',
          GoYeLanguage.yo: 'Fi hàn nínú fódà',
          GoYeLanguage.ha: 'Nuna a babbar fayil',
          GoYeLanguage.ig: 'Gosi n’ime folda',
          GoYeLanguage.fr: 'Afficher dans le dossier',
          GoYeLanguage.pcm: 'Show am for folder',
        },
        'bootError': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The app could not start:',
          GoYeLanguage.yo: 'App náà kò lè bẹ̀rẹ̀:',
          GoYeLanguage.ha: 'App ɗin ya kasa tashi:',
          GoYeLanguage.ig: 'Ngwa ahụ enweghị ike ịmalite:',
          GoYeLanguage.fr: 'L’application n’a pas pu démarrer :',
          GoYeLanguage.pcm: 'The app no fit start:',
        },
        'done': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Done',
          GoYeLanguage.yo: 'Ó ti parí',
          GoYeLanguage.ha: 'An gama',
          GoYeLanguage.ig: 'Emechara',
          GoYeLanguage.fr: 'Terminé',
          GoYeLanguage.pcm: 'Done',
        },
        'save': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Save',
          GoYeLanguage.yo: 'Fi pamọ́',
          GoYeLanguage.ha: 'Ajiye',
          GoYeLanguage.ig: 'Chekwaa',
          GoYeLanguage.fr: 'Enregistrer',
          GoYeLanguage.pcm: 'Save',
        },

        // ------------------------------------------------------------ converts
        'newDecision': <GoYeLanguage, String>{
          GoYeLanguage.en: 'New decision',
          GoYeLanguage.yo: 'Ìpinnu tuntun',
          GoYeLanguage.ha: 'Sabuwar shawara',
          GoYeLanguage.ig: 'Mkpebi ọhụrụ',
          GoYeLanguage.fr: 'Nouvelle décision',
          GoYeLanguage.pcm: 'New decision',
        },
        'addDecision': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Add a decision',
          GoYeLanguage.yo: 'Fi ìpinnu kún',
          GoYeLanguage.ha: 'Ƙara shawara',
          GoYeLanguage.ig: 'Tinye mkpebi',
          GoYeLanguage.fr: 'Ajouter une décision',
          GoYeLanguage.pcm: 'Add decision',
        },
        'saveDecision': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Save decision',
          GoYeLanguage.yo: 'Fi ìpinnu pamọ́',
          GoYeLanguage.ha: 'Ajiye shawara',
          GoYeLanguage.ig: 'Chekwaa mkpebi',
          GoYeLanguage.fr: 'Enregistrer la décision',
          GoYeLanguage.pcm: 'Save decision',
        },
        'followUpMyself': <GoYeLanguage, String>{
          GoYeLanguage.en: 'I will follow up this decision',
          GoYeLanguage.yo: 'Èmi ni yóò tọ́jú ìpinnu yìí',
          GoYeLanguage.ha: 'Zan bibiyar wannan shawara',
          GoYeLanguage.ig: 'Mụ onwe m ga soro mkpebi a',
          GoYeLanguage.fr: 'Je suivrai cette décision',
          GoYeLanguage.pcm: 'Na me go follow up dis decision',
        },
        'followUpMyselfHint': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The Day 1/3/7 reminders will be assigned to you.',
          GoYeLanguage.yo: 'A ó fi ìránnití Ọjọ́ 1/3/7 lé ọ lọ́wọ́.',
          GoYeLanguage.ha: 'Za a ba ka ayyukan tunatarwa na Rana 1/3/7.',
          GoYeLanguage.ig: 'A ga ekenye ọrụ ncheta ụbọchị 1/3/7 gị.',
          GoYeLanguage.fr: 'Les rappels des jours 1/3/7 vous seront assignés.',
          GoYeLanguage.pcm: 'Di Day 1/3/7 reminders go dey your hand.',
        },
        'followUpLeaderHint': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'The reminders will be assigned to the unit leader, where one is named.',
          GoYeLanguage.yo:
              'A ó fi àwọn ìránnití lé olórí ẹ̀ka lọ́wọ́, níbi tí a bá ti dárúkọ rẹ̀.',
          GoYeLanguage.ha:
              'Za a ba shugaban sashen ayyukan tunatarwa, inda aka ambaci shi.',
          GoYeLanguage.ig:
              'A ga ekenye ọrụ ncheta ahụ nye onye ndu nkeji, ọ bụrụ na akpọrọ ya aha.',
          GoYeLanguage.fr:
              'Les rappels seront assignés au responsable de l’unité, lorsqu’il est nommé.',
          GoYeLanguage.pcm:
              'Di reminders go dey di unit leader hand, if dem name am.',
        },
        'fullName': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Full name',
          GoYeLanguage.yo: 'Orúkọ kíkún',
          GoYeLanguage.ha: 'Cikakken suna',
          GoYeLanguage.ig: 'Aha zuru oke',
          GoYeLanguage.fr: 'Nom complet',
          GoYeLanguage.pcm: 'Full name',
        },
        'phoneWhatsapp': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Phone / WhatsApp',
          GoYeLanguage.yo: 'Tẹlifóònù / WhatsApp',
          GoYeLanguage.ha: 'Waya / WhatsApp',
          GoYeLanguage.ig: 'Ekwentị / WhatsApp',
          GoYeLanguage.fr: 'Téléphone / WhatsApp',
          GoYeLanguage.pcm: 'Phone / WhatsApp',
        },
        'addressHint': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Address (helps find the nearest parish)',
          GoYeLanguage.yo: 'Adrẹ́sì (ó ń ràn ọ́ lọ́wọ́ láti rí parish tó súnmọ́)',
          GoYeLanguage.ha: 'Adireshi (yana taimaka samun parish mafi kusa)',
          GoYeLanguage.ig: 'Adreesị (na-enyere ịchọta parish kacha nso)',
          GoYeLanguage.fr: 'Adresse (aide à trouver la paroisse la plus proche)',
          GoYeLanguage.pcm: 'Address (e go help find nearest parish)',
        },
        'address': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Address',
          GoYeLanguage.yo: 'Adrẹ́sì',
          GoYeLanguage.ha: 'Adireshi',
          GoYeLanguage.ig: 'Adreesị',
          GoYeLanguage.fr: 'Adresse',
          GoYeLanguage.pcm: 'Address',
        },
        'decisionDate': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Decision date',
          GoYeLanguage.yo: 'Ọjọ́ ìpinnu',
          GoYeLanguage.ha: 'Ranar shawara',
          GoYeLanguage.ig: 'Ụbọchị mkpebi',
          GoYeLanguage.fr: 'Date de la décision',
          GoYeLanguage.pcm: 'Decision date',
        },
        'addedBy': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Added by',
          GoYeLanguage.yo: 'Ẹni tó fi kun',
          GoYeLanguage.ha: 'Wanda ya ƙara',
          GoYeLanguage.ig: 'Onye tinyere ya',
          GoYeLanguage.fr: 'Ajouté par',
          GoYeLanguage.pcm: 'Na im add am',
        },
        'addedByYou': <GoYeLanguage, String>{
          GoYeLanguage.en: 'You',
          GoYeLanguage.yo: 'Ìwọ',
          GoYeLanguage.ha: 'Kai',
          GoYeLanguage.ig: 'Gị',
          GoYeLanguage.fr: 'Vous',
          GoYeLanguage.pcm: 'Na you',
        },
        'followUpBy': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Follow-up by',
          GoYeLanguage.yo: 'Ẹni tó ń tẹ̀lé',
          GoYeLanguage.ha: 'Wanda ke bibiya',
          GoYeLanguage.ig: 'Onye na-esote',
          GoYeLanguage.fr: 'Suivi par',
          GoYeLanguage.pcm: 'Who dey follow am',
        },
        'assignFollowUp': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Assign',
          GoYeLanguage.yo: 'Yàn',
          GoYeLanguage.ha: 'Ba da',
          GoYeLanguage.ig: 'Nye',
          GoYeLanguage.fr: 'Assigner',
          GoYeLanguage.pcm: 'Give person',
        },
        'chooseFollowUp': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Who will follow this decision up?',
          GoYeLanguage.yo: 'Ta ló máa tẹ̀lé ìpinnu yìí?',
          GoYeLanguage.ha: 'Wa zai bibiyi wannan shawara?',
          GoYeLanguage.ig: 'Onye ga-esote mkpebi a?',
          GoYeLanguage.fr: 'Qui suivra cette décision ?',
          GoYeLanguage.pcm: 'Who go follow this decision?',
        },
        'noAssignable': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No one in your scope can be assigned.',
          GoYeLanguage.yo: 'Kò sí ẹni kankan nínú agbègbè rẹ tó lè yàn.',
          GoYeLanguage.ha: 'Babu wanda za a iya ba da aiki a yankinka.',
          GoYeLanguage.ig: 'Onye ọ bụla n\'ime mpaghara gị enweghị ike ịnye ya.',
          GoYeLanguage.fr: 'Personne dans votre périmètre ne peut être assigné.',
          GoYeLanguage.pcm: 'Nobody for your area fit take am.',
        },
        'nearestParish': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nearest parish: ',
          GoYeLanguage.yo: 'Parish tó súnmọ́: ',
          GoYeLanguage.ha: 'Parish mafi kusa: ',
          GoYeLanguage.ig: 'Parish kacha nso: ',
          GoYeLanguage.fr: 'Paroisse la plus proche : ',
          GoYeLanguage.pcm: 'Nearest parish: ',
        },
        'thePerson': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The person',
          GoYeLanguage.yo: 'Ẹni náà',
          GoYeLanguage.ha: 'Mutumin',
          GoYeLanguage.ig: 'Onye ahụ',
          GoYeLanguage.fr: 'La personne',
          GoYeLanguage.pcm: 'The person',
        },
        'registeringIn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Registering in',
          GoYeLanguage.yo: 'Ń forúkọ sí',
          GoYeLanguage.ha: 'Ana yin rijista a',
          GoYeLanguage.ig: 'Na-edebanye aha na',
          GoYeLanguage.fr: 'Enregistrement dans',
          GoYeLanguage.pcm: 'Dey register inside',
        },
        'everyLevelRegisters': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Every level registers converts in its own unit',
          GoYeLanguage.yo: 'Gbogbo ìpele ń forúkọ àwọn tí ó yí padà sí ẹ̀ka tirẹ̀',
          GoYeLanguage.ha: 'Kowane mataki na yin rijistar masu juyawa a rukuninsa',
          GoYeLanguage.ig: 'Ọkwa ọ bụla na-edebanye ndị tụgharịrị na ngalaba ya',
          GoYeLanguage.fr:
              'Chaque niveau enregistre les convertis dans sa propre unité',
          GoYeLanguage.pcm: 'Every level dey register converts for im own unit',
        },
        'unit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Unit',
          GoYeLanguage.yo: 'Ẹ̀ka',
          GoYeLanguage.ha: 'Rukuni',
          GoYeLanguage.ig: 'Ngalaba',
          GoYeLanguage.fr: 'Unité',
          GoYeLanguage.pcm: 'Unit',
        },
        'chooseUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Choose the unit this convert belongs to.',
          GoYeLanguage.yo: 'Yan ẹ̀ka tí ẹni yìí jẹ́.',
          GoYeLanguage.ha: 'Zaɓi rukunin da wannan mutumin yake.',
          GoYeLanguage.ig: 'Họrọ ngalaba onye a nọ.',
          GoYeLanguage.fr: 'Choisissez l’unité de ce converti.',
          GoYeLanguage.pcm: 'Choose the unit wey this convert belong to.',
        },
        'consentAgreement': <GoYeLanguage, String>{
          GoYeLanguage.en:
              '{name} agreed to have their details recorded for follow-up.',
          GoYeLanguage.yo:
              '{name} gbà kí a kọ àwọn àlàyé rẹ̀ sílẹ̀ fún ìtọ́jú.',
          GoYeLanguage.ha:
              '{name} ya amince a rubuta bayanansa don bibiya.',
          GoYeLanguage.ig:
              '{name} kwenyere ka edekọ nkọwa ya maka nlekọta.',
          GoYeLanguage.fr:
              '{name} a accepté que ses données soient enregistrées pour le suivi.',
          GoYeLanguage.pcm:
              '{name} agree make we keep im details for follow-up.',
        },
        'consentRequired': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Consent is required before we store anyone’s details (NDPR/GDPR).',
          GoYeLanguage.yo:
              'Ìgbàwọlé wà ní pàtàkì kí a tó fi àwọn àlàyé ẹnikẹ́ni pamọ́ (NDPR/GDPR).',
          GoYeLanguage.ha:
              'Ana buƙatar izini kafin mu adana bayanan kowa (NDPR/GDPR).',
          GoYeLanguage.ig:
              'A chọrọ nkwenye tupu anyị echekwa nkọwa onye ọ bụla (NDPR/GDPR).',
          GoYeLanguage.fr:
              'Le consentement est obligatoire avant d’enregistrer des données (NDPR/RGPD).',
          GoYeLanguage.pcm:
              'Person must agree before we keep im details (NDPR/GDPR).',
        },
        'journey': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Journey',
          GoYeLanguage.yo: 'Ìrìnàjò',
          GoYeLanguage.ha: 'Tafiya',
          GoYeLanguage.ig: 'Njem',
          GoYeLanguage.fr: 'Parcours',
          GoYeLanguage.pcm: 'Journey',
        },
        'history': <GoYeLanguage, String>{
          GoYeLanguage.en: 'History',
          GoYeLanguage.yo: 'Ìtàn',
          GoYeLanguage.ha: 'Tarihi',
          GoYeLanguage.ig: 'Akụkọ',
          GoYeLanguage.fr: 'Historique',
          GoYeLanguage.pcm: 'History',
        },
        'moveHere': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Move here',
          GoYeLanguage.yo: 'Gbé síbí',
          GoYeLanguage.ha: 'Matsar da nan',
          GoYeLanguage.ig: 'Kwaga ebe a',
          GoYeLanguage.fr: 'Déplacer ici',
          GoYeLanguage.pcm: 'Move come here',
        },
        'promoteToMember': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Promote to member',
          GoYeLanguage.yo: 'Gbé sí ipò ọmọ ẹgbẹ́',
          GoYeLanguage.ha: 'Ɗaukaka zuwa mamba',
          GoYeLanguage.ig: 'Bulie ka ọ bụrụ onye otu',
          GoYeLanguage.fr: 'Promouvoir en membre',
          GoYeLanguage.pcm: 'Promote am to member',
        },
        'promoted': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Promoted to the member register.',
          GoYeLanguage.yo: 'A ti gbé e sí ìwé ọmọ ẹgbẹ́.',
          GoYeLanguage.ha: 'An ɗaukaka zuwa rijistar mamba.',
          GoYeLanguage.ig: 'Ebuliwo ya na ndekọ ndị otu.',
          GoYeLanguage.fr: 'Promu au registre des membres.',
          GoYeLanguage.pcm: 'We promote am to member register.',
        },
        'readOnlyOtherUnit': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'This convert belongs to another unit, so it is read-only for you.',
          GoYeLanguage.yo:
              'Ẹ̀ka mìíràn ni ẹni yìí jẹ́, nítorí náà ìwọ kò lè yí i padà.',
          GoYeLanguage.ha:
              'Wannan mutumin na wani rukuni ne, don haka ba za ka iya canza shi ba.',
          GoYeLanguage.ig:
              'Onye a bụ nke ngalaba ọzọ, yabụ ị gaghị agbanwe ya.',
          GoYeLanguage.fr:
              'Ce converti appartient à une autre unité : lecture seule pour vous.',
          GoYeLanguage.pcm:
              'This convert belong to another unit, so you no fit change am.',
        },
        'noHistoryYet': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The database records every stage change. None yet.',
          GoYeLanguage.yo: 'Databésì ń kọ gbogbo ìyípadà. Kò sí kankan.',
          GoYeLanguage.ha: 'Database na rubuta kowane canji. Babu tukuna.',
          GoYeLanguage.ig: 'Nchekwa data na-edeko mgbanwe ọ bụla. Ọ dịbeghị.',
          GoYeLanguage.fr:
              'La base enregistre chaque changement d’étape. Aucun pour l’instant.',
          GoYeLanguage.pcm: 'Database dey record every stage change. None yet.',
        },
        'searchConverts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Search by name or phone',
          GoYeLanguage.yo: 'Wá pẹ̀lú orúkọ tàbí tẹlifóònù',
          GoYeLanguage.ha: 'Bincika da suna ko waya',
          GoYeLanguage.ig: 'Chọọ site n’aha ma ọ bụ ekwentị',
          GoYeLanguage.fr: 'Rechercher par nom ou téléphone',
          GoYeLanguage.pcm: 'Search by name or phone',
        },
        'allStages': <GoYeLanguage, String>{
          GoYeLanguage.en: 'All stages',
          GoYeLanguage.yo: 'Gbogbo ìpele',
          GoYeLanguage.ha: 'Duk matakai',
          GoYeLanguage.ig: 'Ọkwa niile',
          GoYeLanguage.fr: 'Toutes les étapes',
          GoYeLanguage.pcm: 'All stages',
        },
        'loadingConverts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Loading converts…',
          GoYeLanguage.yo: 'Ń gbé àwọn tí ó yí padà wá…',
          GoYeLanguage.ha: 'Ana ɗauko masu juyawa…',
          GoYeLanguage.ig: 'Na-ebu ndị tụgharịrị…',
          GoYeLanguage.fr: 'Chargement des convertis…',
          GoYeLanguage.pcm: 'Dey load converts…',
        },
        'couldNotLoadConverts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load converts.',
          GoYeLanguage.yo: 'Kò lè gbé àwọn tí ó yí padà wá.',
          GoYeLanguage.ha: 'An kasa ɗauko masu juyawa.',
          GoYeLanguage.ig: 'Enweghị ike ibute ndị tụgharịrị.',
          GoYeLanguage.fr: 'Impossible de charger les convertis.',
          GoYeLanguage.pcm: 'We no fit load converts.',
        },
        'noConvertsYet': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No converts yet',
          GoYeLanguage.yo: 'Kò sí ẹni tí ó yí padà',
          GoYeLanguage.ha: 'Babu masu juyawa tukuna',
          GoYeLanguage.ig: 'Enweghị onye tụgharịrị',
          GoYeLanguage.fr: 'Aucun converti pour l’instant',
          GoYeLanguage.pcm: 'No converts yet',
        },
        'nothingMatchesFilter': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing matches that filter',
          GoYeLanguage.yo: 'Kò sí nǹkan tó bá àlẹ̀mọ́ náà mu',
          GoYeLanguage.ha: 'Babu abin da ya dace da wannan tace',
          GoYeLanguage.ig: 'Ọnweghị ihe kwekọrọ na nhọrọ ahụ',
          GoYeLanguage.fr: 'Aucun résultat pour ce filtre',
          GoYeLanguage.pcm: 'Nothing match that filter',
        },
        'convertsAppear': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Converts appear here as soon as any unit registers one.',
          GoYeLanguage.yo: 'Àwọn ẹni tí ó yí padà yóò farahàn ní kété tí ẹ̀ka kan bá forúkọ wọn.',
          GoYeLanguage.ha:
              'Masu juyawa za su bayyana nan da zarar wani rukuni ya yi rijista.',
          GoYeLanguage.ig:
              'Ndị tụgharịrị ga-apụta ebe a ozugbo ngalaba ọ bụla debara aha.',
          GoYeLanguage.fr:
              'Les convertis apparaissent ici dès qu’une unité en enregistre un.',
          GoYeLanguage.pcm:
              'Converts go show here once any unit register one.',
        },
        'registerFirstDecision': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Register the first decision in your unit.',
          GoYeLanguage.yo: 'Forúkọ ìpinnu àkọ́kọ́ sí ẹ̀ka rẹ.',
          GoYeLanguage.ha: 'Yi rijistar shawara ta farko a rukuninka.',
          GoYeLanguage.ig: 'Debanye mkpebi mbụ na ngalaba gị.',
          GoYeLanguage.fr: 'Enregistrez la première décision de votre unité.',
          GoYeLanguage.pcm: 'Register the first decision for your unit.',
        },

        // ------------------------------------------------------------ members
        'addMember': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Add member',
          GoYeLanguage.yo: 'Fi ọmọ ẹgbẹ́ kún',
          GoYeLanguage.ha: 'Ƙara mamba',
          GoYeLanguage.ig: 'Tinye onye otu',
          GoYeLanguage.fr: 'Ajouter un membre',
          GoYeLanguage.pcm: 'Add member',
        },
        'addAMember': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Add a member',
          GoYeLanguage.yo: 'Fi ọmọ ẹgbẹ́ kún',
          GoYeLanguage.ha: 'Ƙara mamba',
          GoYeLanguage.ig: 'Tinye onye otu',
          GoYeLanguage.fr: 'Ajouter un membre',
          GoYeLanguage.pcm: 'Add member',
        },
        'editMember': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Edit member',
          GoYeLanguage.yo: 'Ṣàtúnṣe ọmọ ẹgbẹ́',
          GoYeLanguage.ha: 'Gyara mamba',
          GoYeLanguage.ig: 'Dezie onye otu',
          GoYeLanguage.fr: 'Modifier le membre',
          GoYeLanguage.pcm: 'Edit member',
        },
        'saveChanges': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Save changes',
          GoYeLanguage.yo: 'Fi àwọn àyípadà pamọ́',
          GoYeLanguage.ha: 'Ajiye canje-canje',
          GoYeLanguage.ig: 'Chekwaa mgbanwe',
          GoYeLanguage.fr: 'Enregistrer',
          GoYeLanguage.pcm: 'Save changes',
        },
        'enterMemberName': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Enter the member’s full name.',
          GoYeLanguage.yo: 'Tẹ orúkọ kíkún ọmọ ẹgbẹ́ náà.',
          GoYeLanguage.ha: 'Shigar da cikakken sunan mamban.',
          GoYeLanguage.ig: 'Tinye aha zuru oke onye otu ahụ.',
          GoYeLanguage.fr: 'Saisissez le nom complet du membre.',
          GoYeLanguage.pcm: 'Put the member full name.',
        },
        'chooseRegisterUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Choose the unit whose register holds this member.',
          GoYeLanguage.yo: 'Yan ẹ̀ka tí ìwé rẹ̀ ní ọmọ ẹgbẹ́ yìí.',
          GoYeLanguage.ha: 'Zaɓi rukunin da rijistar wannan mamba take.',
          GoYeLanguage.ig: 'Họrọ ngalaba ndekọ onye otu a nọ.',
          GoYeLanguage.fr: 'Choisissez l’unité dont le registre contient ce membre.',
          GoYeLanguage.pcm: 'Choose the unit wey get this member register.',
        },
        'duplicateWarns': <GoYeLanguage, String>{
          GoYeLanguage.en: 'A duplicate number warns, it does not block',
          GoYeLanguage.yo: 'Nọ́mbà tó ń wà tẹ́lẹ̀ ń kìlọ̀, kò ṣèdíwọ́',
          GoYeLanguage.ha: 'Lambar da ta riga ta kasance tana faɗakarwa, ba ta hanawa',
          GoYeLanguage.ig: 'Nọmba oge abụọ na-adọ aka ná ntị, ọ naghị egbochi',
          GoYeLanguage.fr: 'Un numéro en double avertit sans bloquer',
          GoYeLanguage.pcm: 'If number dey two times, we warn, we no block am',
        },
        'duplicateOn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Saved. This phone number is also on another member.',
          GoYeLanguage.yo: 'A ti fi pamọ́. Nọ́mbà yìí tún wà lórí ọmọ ẹgbẹ́ mìíràn.',
          GoYeLanguage.ha: 'An ajiye. Wannan lambar tana kuma akan wani mamba.',
          GoYeLanguage.ig: 'Echekwara. Nọmba a dịkwa na onye otu ọzọ.',
          GoYeLanguage.fr:
              'Enregistré. Ce numéro figure aussi sur un autre membre.',
          GoYeLanguage.pcm: 'We save am. This number dey another member too.',
        },
        'department': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Department (e.g. Ushering)',
          GoYeLanguage.yo: 'Ẹ̀ka iṣẹ́ (àpẹẹrẹ: Ìkíni)',
          GoYeLanguage.ha: 'Sashe (misali: Maraba)',
          GoYeLanguage.ig: 'Ngalaba ọrụ (dịka: Nnabata)',
          GoYeLanguage.fr: 'Département (ex. accueil)',
          GoYeLanguage.pcm: 'Department (like Ushering)',
        },
        'gender': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Gender',
          GoYeLanguage.yo: 'Àkọ́bí',
          GoYeLanguage.ha: 'Jinsi',
          GoYeLanguage.ig: 'Okike',
          GoYeLanguage.fr: 'Sexe',
          GoYeLanguage.pcm: 'Gender',
        },
        'female': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Female',
          GoYeLanguage.yo: 'Obìnrin',
          GoYeLanguage.ha: 'Mace',
          GoYeLanguage.ig: 'Nwanyị',
          GoYeLanguage.fr: 'Femme',
          GoYeLanguage.pcm: 'Woman',
        },
        'male': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Male',
          GoYeLanguage.yo: 'Ọkùnrin',
          GoYeLanguage.ha: 'Namiji',
          GoYeLanguage.ig: 'Nwoke',
          GoYeLanguage.fr: 'Homme',
          GoYeLanguage.pcm: 'Man',
        },
        'maritalStatus': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Marital status',
          GoYeLanguage.yo: 'Ipò ìgbéyàwó',
          GoYeLanguage.ha: 'Matsayin aure',
          GoYeLanguage.ig: 'Ọnọdụ alụmdi',
          GoYeLanguage.fr: 'Situation familiale',
          GoYeLanguage.pcm: 'Marital status',
        },
        'single': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Single',
          GoYeLanguage.yo: 'Àpọ́n',
          GoYeLanguage.ha: 'Mara aure',
          GoYeLanguage.ig: 'Na-alụbeghị',
          GoYeLanguage.fr: 'Célibataire',
          GoYeLanguage.pcm: 'Single',
        },
        'married': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Married',
          GoYeLanguage.yo: 'Olórí ìdílé',
          GoYeLanguage.ha: 'Mai aure',
          GoYeLanguage.ig: 'Lụrụ di',
          GoYeLanguage.fr: 'Marié(e)',
          GoYeLanguage.pcm: 'Married',
        },
        'widowed': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Widowed',
          GoYeLanguage.yo: 'Opó',
          GoYeLanguage.ha: 'Gwauruwa',
          GoYeLanguage.ig: 'Nwanyị di ya nwụrụ',
          GoYeLanguage.fr: 'Veuf/Veuve',
          GoYeLanguage.pcm: 'Widow',
        },
        'divorced': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Divorced',
          GoYeLanguage.yo: 'Ọ̀rẹ́ tí ó ti kọra',
          GoYeLanguage.ha: 'An kashe aure',
          GoYeLanguage.ig: 'Agbara alụmdi',
          GoYeLanguage.fr: 'Divorcé(e)',
          GoYeLanguage.pcm: 'Divorce',
        },
        'emailOptional': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Email (optional)',
          GoYeLanguage.yo: 'Ímeèlì (kò pọn dandan)',
          GoYeLanguage.ha: 'Imel (na zaɓi)',
          GoYeLanguage.ig: 'Email (ọ bụghị mmanye)',
          GoYeLanguage.fr: 'E-mail (facultatif)',
          GoYeLanguage.pcm: 'Email (no be must)',
        },
        'registerIn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Register in',
          GoYeLanguage.yo: 'Forúkọ sí',
          GoYeLanguage.ha: 'Yi rijista a',
          GoYeLanguage.ig: 'Debanye aha na',
          GoYeLanguage.fr: 'Enregistrer dans',
          GoYeLanguage.pcm: 'Register inside',
        },
        'adminAnywhere': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Admin can add anywhere; a leader adds to their own unit.',
          GoYeLanguage.yo: 'Alákóso lè fi kún ibikíbi; aṣáájú ń fi kún ẹ̀ka tirẹ̀.',
          GoYeLanguage.ha: 'Admin na iya ƙarawa a ko’ina; shugaba yana ƙarawa a rukuninsa.',
          GoYeLanguage.ig: 'Onye nchịkwa nwere ike itinye ebe ọ bụla; onye ndu na-atinye na ngalaba ya.',
          GoYeLanguage.fr:
              'L’admin ajoute partout ; un responsable ajoute à sa propre unité.',
          GoYeLanguage.pcm: 'Admin fit add anywhere; leader dey add for im unit.',
        },
        'duplicateOnOther': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Saved. This phone number is also on {name}’s record — check it is not the same person.',
          GoYeLanguage.yo:
              'A ti fi pamọ́. Nọ́mbà yìí tún wà lórí àkọsílẹ̀ {name} — ṣàyẹ̀wò '
              'pé kì í ṣe ẹni kan náà.',
          GoYeLanguage.ha:
              'An ajiye. Wannan lambar tana kuma kan rikodin {name} — duba kada '
              'su kasance mutum ɗaya.',
          GoYeLanguage.ig:
              'Echekwara. Nọmba a dịkwa na ndekọ {name} — lelee na ọ bụghị otu onye.',
          GoYeLanguage.fr:
              'Enregistré. Ce numéro figure aussi sur la fiche de {name} — '
              'vérifiez qu’il ne s’agit pas de la même personne.',
          GoYeLanguage.pcm:
              'We save am. This number dey {name} record too — check say no be '
              'the same person.',
        },
        'importFromCsv': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Import from CSV',
          GoYeLanguage.yo: 'Gba wọlé láti CSV',
          GoYeLanguage.ha: 'Shigo da daga CSV',
          GoYeLanguage.ig: 'Bubata site na CSV',
          GoYeLanguage.fr: 'Importer depuis un CSV',
          GoYeLanguage.pcm: 'Import from CSV',
        },
        'exportRegisterCsv': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Export my register as CSV',
          GoYeLanguage.yo: 'Gbé ìwé mi jáde gẹ́gẹ́ bí CSV',
          GoYeLanguage.ha: 'Fitar da rijistata a matsayin CSV',
          GoYeLanguage.ig: 'Bupụta ndekọ m dịka CSV',
          GoYeLanguage.fr: 'Exporter mon registre en CSV',
          GoYeLanguage.pcm: 'Export my register as CSV',
        },
        'searchMembers': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Search name, phone or department',
          GoYeLanguage.yo: 'Wá orúkọ, tẹlifóònù tàbí ẹ̀ka iṣẹ́',
          GoYeLanguage.ha: 'Bincika suna, waya ko sashe',
          GoYeLanguage.ig: 'Chọọ aha, ekwentị ma ọ bụ ngalaba',
          GoYeLanguage.fr: 'Rechercher nom, téléphone ou département',
          GoYeLanguage.pcm: 'Search name, phone or department',
        },
        'loadingRegister': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Loading the register…',
          GoYeLanguage.yo: 'Ń gbé ìwé náà wá…',
          GoYeLanguage.ha: 'Ana ɗauko rijistan…',
          GoYeLanguage.ig: 'Na-ebu ndekọ…',
          GoYeLanguage.fr: 'Chargement du registre…',
          GoYeLanguage.pcm: 'Dey load register…',
        },
        'couldNotLoadMembers': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load members.',
          GoYeLanguage.yo: 'Kò lè gbé àwọn ọmọ ẹgbẹ́ wá.',
          GoYeLanguage.ha: 'An kasa ɗauko mambobi.',
          GoYeLanguage.ig: 'Enweghị ike ibute ndị otu.',
          GoYeLanguage.fr: 'Impossible de charger les membres.',
          GoYeLanguage.pcm: 'We no fit load members.',
        },
        'noMembersYet': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No members yet',
          GoYeLanguage.yo: 'Kò sí ọmọ ẹgbẹ́',
          GoYeLanguage.ha: 'Babu mambobi tukuna',
          GoYeLanguage.ig: 'Enweghị ndị otu',
          GoYeLanguage.fr: 'Aucun membre pour l’instant',
          GoYeLanguage.pcm: 'No members yet',
        },
        'membersAppear': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Members added by any unit appear here.',
          GoYeLanguage.yo: 'Àwọn ọmọ ẹgbẹ́ tí ẹ̀ka kankan fi kún yóò farahàn níbí.',
          GoYeLanguage.ha: 'Mambobin da kowane rukuni ya ƙara za su bayyana nan.',
          GoYeLanguage.ig: 'Ndị otu ngalaba ọ bụla tinyere ga-apụta ebe a.',
          GoYeLanguage.fr:
              'Les membres ajoutés par une unité apparaissent ici.',
          GoYeLanguage.pcm: 'Members wey any unit add go show here.',
        },
        'addFirstMember': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Add the first member of your unit, or import a CSV from Excel.',
          GoYeLanguage.yo: 'Fi ọmọ ẹgbẹ́ àkọ́kọ́ sí ẹ̀ka rẹ, tàbí gba CSV wọlé láti Excel.',
          GoYeLanguage.ha:
              'Ƙara mamba na farko na rukuninka, ko shigo da CSV daga Excel.',
          GoYeLanguage.ig:
              'Tinye onye otu mbụ na ngalaba gị, ma ọ bụ bubata CSV site na Excel.',
          GoYeLanguage.fr:
              'Ajoutez le premier membre de votre unité ou importez un CSV depuis Excel.',
          GoYeLanguage.pcm:
              'Add the first member for your unit, or import CSV from Excel.',
        },
        'memberActions': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Member actions',
          GoYeLanguage.yo: 'Iṣẹ́ lórí ọmọ ẹgbẹ́',
          GoYeLanguage.ha: 'Ayyukan mamba',
          GoYeLanguage.ig: 'Omume onye otu',
          GoYeLanguage.fr: 'Actions du membre',
          GoYeLanguage.pcm: 'Member actions',
        },
        'deactivateExplanation': <GoYeLanguage, String>{
          GoYeLanguage.en:
              '{name} leaves the active roll but the record stays, so totals can be audited later.',
          GoYeLanguage.yo:
              '{name} kúrò nínú àkọsílẹ̀ aláàyè ṣùgbọ́n àkọsílẹ̀ náà wà, kí a lè '
              'ṣàyẹ̀wò ìṣirò nígbà mìíràn.',
          GoYeLanguage.ha:
              '{name} zai fita daga lissafin aiki amma rikodin zai kasance, don a '
              'iya duba jimillar daga baya.',
          GoYeLanguage.ig:
              '{name} ga-apụ na ndekọ ndị nọ n’ọrụ mana ndekọ ga-anọgide, ka e '
              'nwee ike nyocha mkpokọta mechaa.',
          GoYeLanguage.fr:
              '{name} quitte la liste active mais l’enregistrement reste, afin '
              'que les totaux puissent être vérifiés plus tard.',
          GoYeLanguage.pcm:
              '{name} go comot from active roll but the record go stay, so we fit '
              'check the total later.',
        },
        'inactive': <GoYeLanguage, String>{
          GoYeLanguage.en: 'inactive',
          GoYeLanguage.yo: 'kò ṣiṣẹ́',
          GoYeLanguage.ha: 'ba ya aiki',
          GoYeLanguage.ig: 'adịghị arụ ọrụ',
          GoYeLanguage.fr: 'inactif',
          GoYeLanguage.pcm: 'inactive',
        },
        'toSync': <GoYeLanguage, String>{
          GoYeLanguage.en: 'to sync',
          GoYeLanguage.yo: 'láti ṣe ìsopọ̀',
          GoYeLanguage.ha: 'don daidaitawa',
          GoYeLanguage.ig: 'ka emekọrịta',
          GoYeLanguage.fr: 'à synchroniser',
          GoYeLanguage.pcm: 'to sync',
        },
        'deactivateMemberQuestion': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Deactivate this member?',
          GoYeLanguage.yo: 'Pa ọmọ ẹgbẹ́ yìí rẹ̀?',
          GoYeLanguage.ha: 'A kashe wannan mamba?',
          GoYeLanguage.ig: 'Kwụsị onye otu a?',
          GoYeLanguage.fr: 'Désactiver ce membre ?',
          GoYeLanguage.pcm: 'Deactivate this member?',
        },
        'deactivate': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Deactivate',
          GoYeLanguage.yo: 'Pa rẹ̀',
          GoYeLanguage.ha: 'Kashe',
          GoYeLanguage.ig: 'Kwụsị',
          GoYeLanguage.fr: 'Désactiver',
          GoYeLanguage.pcm: 'Deactivate',
        },
        'privacyAndData': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Privacy & data',
          GoYeLanguage.yo: 'Àṣírí & dátà',
          GoYeLanguage.ha: 'Sirri & bayanai',
          GoYeLanguage.ig: 'Nzuzo & data',
          GoYeLanguage.fr: 'Confidentialité et données',
          GoYeLanguage.pcm: 'Privacy & data',
        },
        'exportRegister': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Export the register',
          GoYeLanguage.yo: 'Gbé ìwé náà jáde',
          GoYeLanguage.ha: 'Fitar da rijistan',
          GoYeLanguage.ig: 'Bupụta ndekọ',
          GoYeLanguage.fr: 'Exporter le registre',
          GoYeLanguage.pcm: 'Export the register',
        },
        'exportOpensBrowser': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'The download opens in your browser, so the file lands in your '
              'Downloads folder. Only the rows you may see are exported.',
          GoYeLanguage.yo:
              'Ìgbé-ìsọlẹ̀ yóò ṣí nínú browser rẹ, kí fáìlì náà wà nínú folda '
              'Downloads. Àwọn ìlà tí ìwọ lè rí nìkan ni a ó gbé jáde.',
          GoYeLanguage.ha:
              'Saukarwar zai buɗe a browser ɗinka, fayil ɗin zai shiga foldar '
              'Downloads. Layukan da kake iya gani ne kawai za a fitar.',
          GoYeLanguage.ig:
              'Nbudata ga-emeghe na browser gị, faịlụ ga-abanye na folda '
              'Downloads. Naanị ahịrị ị na-ahụ ka a ga-ebupụta.',
          GoYeLanguage.fr:
              'Le téléchargement s’ouvre dans votre navigateur et le fichier '
              'arrive dans votre dossier Téléchargements. Seules les lignes que '
              'vous pouvez voir sont exportées.',
          GoYeLanguage.pcm:
              'The download go open for your browser, so the file go land for '
              'your Downloads folder. Na only the rows you fit see we dey export.',
        },
        'importMembers': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Import members',
          GoYeLanguage.yo: 'Gba àwọn ọmọ ẹgbẹ́ wọlé',
          GoYeLanguage.ha: 'Shigo da mambobi',
          GoYeLanguage.ig: 'Bubata ndị otu',
          GoYeLanguage.fr: 'Importer des membres',
          GoYeLanguage.pcm: 'Import members',
        },
        'pasteCsvFirst': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Paste the CSV rows first.',
          GoYeLanguage.yo: 'Kọ́kọ́ fi àwọn ìlà CSV mọ́.',
          GoYeLanguage.ha: 'Da farko liƙa layukan CSV.',
          GoYeLanguage.ig: 'Bunye ahịrị CSV na mbụ.',
          GoYeLanguage.fr: 'Collez d’abord les lignes CSV.',
          GoYeLanguage.pcm: 'First paste the CSV rows.',
        },
        'pasteFromClipboard': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Paste from clipboard',
          GoYeLanguage.yo: 'Fi mọ́ láti clipboard',
          GoYeLanguage.ha: 'Liƙa daga clipboard',
          GoYeLanguage.ig: 'Bunye site na clipboard',
          GoYeLanguage.fr: 'Coller depuis le presse-papiers',
          GoYeLanguage.pcm: 'Paste from clipboard',
        },
        'importRows': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Import rows',
          GoYeLanguage.yo: 'Gba àwọn ìlà wọlé',
          GoYeLanguage.ha: 'Shigo da layuka',
          GoYeLanguage.ig: 'Bubata ahịrị',
          GoYeLanguage.fr: 'Importer les lignes',
          GoYeLanguage.pcm: 'Import rows',
        },
        'rowsAdded': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} added',
          GoYeLanguage.yo: 'A fi {count} kún',
          GoYeLanguage.ha: 'An ƙara {count}',
          GoYeLanguage.ig: 'Etinyere {count}',
          GoYeLanguage.fr: '{count} ajouté(s)',
          GoYeLanguage.pcm: 'We add {count}',
        },
        'duplicatePhones': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} duplicate phone',
          GoYeLanguage.yo: '{count} nọ́mbà tó ń wà tẹ́lẹ̀',
          GoYeLanguage.ha: '{count} lamba mai maimaituwa',
          GoYeLanguage.ig: '{count} nọmba oge abụọ',
          GoYeLanguage.fr: '{count} doublon(s) de numéro',
          GoYeLanguage.pcm: '{count} duplicate phone',
        },
        'rowsRejected': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} row(s) rejected',
          GoYeLanguage.yo: 'A kọ̀ ìlà {count}',
          GoYeLanguage.ha: 'An ƙi layuka {count}',
          GoYeLanguage.ig: 'Ajụrụ ahịrị {count}',
          GoYeLanguage.fr: '{count} ligne(s) rejetée(s)',
          GoYeLanguage.pcm: 'We reject {count} row(s)',
        },
        'rowError': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Row {row}: {message}',
          GoYeLanguage.yo: 'Ìlà {row}: {message}',
          GoYeLanguage.ha: 'Layi {row}: {message}',
          GoYeLanguage.ig: 'Ahịrị {row}: {message}',
          GoYeLanguage.fr: 'Ligne {row} : {message}',
          GoYeLanguage.pcm: 'Row {row}: {message}',
        },
        'excelCsvHint': <GoYeLanguage, String>{
          GoYeLanguage.en: 'In Excel: File > Save as > CSV. The first line is the header.',
          GoYeLanguage.yo:
              'Nínú Excel: File > Save as > CSV. Ìlà àkọ́kọ́ ni àkọlé.',
          GoYeLanguage.ha:
              'A cikin Excel: File > Save as > CSV. Layi na farko shine kanun.',
          GoYeLanguage.ig:
              'Na Excel: File > Save as > CSV. Ahịrị mbụ bụ isiokwu.',
          GoYeLanguage.fr:
              'Dans Excel : Fichier > Enregistrer sous > CSV. La première ligne est l’en-tête.',
          GoYeLanguage.pcm:
              'Inside Excel: File > Save as > CSV. The first line na the header.',
        },

        // ------------------------------------------------------------ follow-up
        'escalateNow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Escalate overdue reminders now',
          GoYeLanguage.yo: 'Gbé àwọn ìránnilétí tó ti pẹ́ ga',
          GoYeLanguage.ha: 'Ɗaga tunatarwa da suka wuce lokaci yanzu',
          GoYeLanguage.ig: 'Bulie ihe ncheta gafere oge ugbu a',
          GoYeLanguage.fr: 'Escalader les rappels en retard',
          GoYeLanguage.pcm: 'Escalate overdue reminders now',
        },
        'showingMyTasks': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Showing my tasks',
          GoYeLanguage.yo: 'Ń fi àwọn iṣẹ́ mi hàn',
          GoYeLanguage.ha: 'Ana nuna ayyukana',
          GoYeLanguage.ig: 'Na-egosi ọrụ m',
          GoYeLanguage.fr: 'Mes tâches',
          GoYeLanguage.pcm: 'Dey show my tasks',
        },
        'showingWholeUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Showing the whole unit',
          GoYeLanguage.yo: 'Ń fi gbogbo ẹ̀ka hàn',
          GoYeLanguage.ha: 'Ana nuna dukan rukuni',
          GoYeLanguage.ig: 'Na-egosi ngalaba niile',
          GoYeLanguage.fr: 'Toute l’unité',
          GoYeLanguage.pcm: 'Dey show the whole unit',
        },
        'overdue': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Overdue',
          GoYeLanguage.yo: 'Ó ti pẹ́',
          GoYeLanguage.ha: 'Ya wuce lokaci',
          GoYeLanguage.ig: 'Gafere oge',
          GoYeLanguage.fr: 'En retard',
          GoYeLanguage.pcm: 'Overdue',
        },
        'all': <GoYeLanguage, String>{
          GoYeLanguage.en: 'All',
          GoYeLanguage.yo: 'Gbogbo',
          GoYeLanguage.ha: 'Duka',
          GoYeLanguage.ig: 'Niile',
          GoYeLanguage.fr: 'Tout',
          GoYeLanguage.pcm: 'All',
        },
        'loadingReminders': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Loading reminders…',
          GoYeLanguage.yo: 'Ń gbé àwọn ìránnilétí wá…',
          GoYeLanguage.ha: 'Ana ɗauko tunatarwa…',
          GoYeLanguage.ig: 'Na-ebu ihe ncheta…',
          GoYeLanguage.fr: 'Chargement des rappels…',
          GoYeLanguage.pcm: 'Dey load reminders…',
        },
        'couldNotLoadReminders': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load your reminders.',
          GoYeLanguage.yo: 'Kò lè gbé àwọn ìránnilétí rẹ wá.',
          GoYeLanguage.ha: 'An kasa ɗauko tunatarwarka.',
          GoYeLanguage.ig: 'Enweghị ike ibute ihe ncheta gị.',
          GoYeLanguage.fr: 'Impossible de charger vos rappels.',
          GoYeLanguage.pcm: 'We no fit load your reminders.',
        },
        'nothingOverdue': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing is overdue',
          GoYeLanguage.yo: 'Kò sí nǹkan tó ti pẹ́',
          GoYeLanguage.ha: 'Babu abin da ya wuce lokaci',
          GoYeLanguage.ig: 'Ọnweghị ihe gafere oge',
          GoYeLanguage.fr: 'Rien en retard',
          GoYeLanguage.pcm: 'Nothing overdue',
        },
        'nothingDue': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing due right now',
          GoYeLanguage.yo: 'Kò sí nǹkan tó yẹ ní báyìí',
          GoYeLanguage.ha: 'Babu abin da ya kamata yanzu',
          GoYeLanguage.ig: 'Ọnweghị ihe kwesịrị ugbu a',
          GoYeLanguage.fr: 'Rien à faire maintenant',
          GoYeLanguage.pcm: 'Nothing due now',
        },
        'everyReminderOnTime': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Every reminder is on time. That is the goal.',
          GoYeLanguage.yo: 'Gbogbo ìránnilétí wà lákòókò. Ìyẹn ni èrò.',
          GoYeLanguage.ha: 'Kowane tunatarwa yana kan lokaci. Wannan ne manufa.',
          GoYeLanguage.ig: 'Ihe ncheta ọ bụla bịara n’oge. Nke ahụ bụ ebumnuche.',
          GoYeLanguage.fr:
              'Tous les rappels sont à l’heure. C’est l’objectif.',
          GoYeLanguage.pcm: 'Every reminder dey on time. Na that be the goal.',
        },
        'remindersAutoCreate': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Registering a convert creates the Day 1, 3, 7 and weekly reminders.',
          GoYeLanguage.yo:
              'Fíforúkọ ẹni tó yí padà ń dá àwọn ìránnilétí Ọjọ́ 1, 3, 7 àti '
              'ọ̀sẹ̀ọ̀sẹ̀.',
          GoYeLanguage.ha:
              'Yin rijistar mai juyawa yana ƙirƙirar tunatarwar Rana 1, 3, 7 da '
              'na mako-mako.',
          GoYeLanguage.ig:
              'Idenye aha onye tụgharịrị na-emepụta ihe ncheta Ụbọchị 1, 3, 7 na '
              'nke izu.',
          GoYeLanguage.fr:
              'Enregistrer un converti crée les rappels Jour 1, 3, 7 et hebdomadaires.',
          GoYeLanguage.pcm:
              'When you register convert, Day 1, 3, 7 and weekly reminders show up.',
        },
        'dueToday': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Due today',
          GoYeLanguage.yo: 'Yẹ lónìí',
          GoYeLanguage.ha: 'Ya kamata yau',
          GoYeLanguage.ig: 'Kwesịrị taa',
          GoYeLanguage.fr: "À faire aujourd'hui",
          GoYeLanguage.pcm: 'Due today',
        },
        'doneThisWeek': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Done this week',
          GoYeLanguage.yo: 'Ti parí lọ́sẹ̀ yìí',
          GoYeLanguage.ha: 'An gama wannan makon',
          GoYeLanguage.ig: 'Emechara izu a',
          GoYeLanguage.fr: 'Terminés cette semaine',
          GoYeLanguage.pcm: 'Done this week',
        },
        'taskCall': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Day 1 — call (within 24 h)',
          GoYeLanguage.yo: 'Ọjọ́ 1 — pè (láàárín wákàtí 24)',
          GoYeLanguage.ha: 'Rana 1 — kira (cikin awa 24)',
          GoYeLanguage.ig: 'Ụbọchị 1 — kpọọ (n’ime awa 24)',
          GoYeLanguage.fr: 'Jour 1 — appeler (sous 24 h)',
          GoYeLanguage.pcm: 'Day 1 — call (inside 24 h)',
        },
        'taskPray': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Day 3 — pray with them',
          GoYeLanguage.yo: 'Ọjọ́ 3 — gbàdúrà pẹ̀lú wọn',
          GoYeLanguage.ha: 'Rana 3 — yi addu’a tare da su',
          GoYeLanguage.ig: 'Ụbọchị 3 — kpee ekpere ha',
          GoYeLanguage.fr: 'Jour 3 — prier avec eux',
          GoYeLanguage.pcm: 'Day 3 — pray with dem',
        },
        'taskVisit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Day 7 — visit',
          GoYeLanguage.yo: 'Ọjọ́ 7 — bẹ̀ wá',
          GoYeLanguage.ha: 'Rana 7 — ziyarta',
          GoYeLanguage.ig: 'Ụbọchị 7 — gaa leta',
          GoYeLanguage.fr: 'Jour 7 — visite',
          GoYeLanguage.pcm: 'Day 7 — go visit',
        },
        'taskWeekly': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Weekly follow-up',
          GoYeLanguage.yo: 'Ìtọ́jú ọ̀sẹ̀ọ̀sẹ̀',
          GoYeLanguage.ha: 'Bibiya na mako-mako',
          GoYeLanguage.ig: 'Nlekọta kwa izu',
          GoYeLanguage.fr: 'Suivi hebdomadaire',
          GoYeLanguage.pcm: 'Weekly follow-up',
        },
        'taskCheckIn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Week 2 — check in',
          GoYeLanguage.yo: 'Ọ̀sẹ̀ 2 — ṣàyẹ̀wò',
          GoYeLanguage.ha: 'Mako 2 — duba',
          GoYeLanguage.ig: 'Izu 2 — lelee',
          GoYeLanguage.fr: 'Semaine 2 — prendre des nouvelles',
          GoYeLanguage.pcm: 'Week 2 — check on am',
        },
        'percentComplete': <GoYeLanguage, String>{
          GoYeLanguage.en: '{rate}% complete',
          GoYeLanguage.yo: '{rate}% ti parí',
          GoYeLanguage.ha: '{rate}% an gama',
          GoYeLanguage.ig: '{rate}% emechaala',
          GoYeLanguage.fr: '{rate} % terminé',
          GoYeLanguage.pcm: '{rate}% finish',
        },
        'lateLevel': <GoYeLanguage, String>{
          GoYeLanguage.en: 'late · L{level}',
          GoYeLanguage.yo: 'ó pẹ́ · L{level}',
          GoYeLanguage.ha: 'ya makara · L{level}',
          GoYeLanguage.ig: 'ọ gbara mbo · L{level}',
          GoYeLanguage.fr: 'en retard · N{level}',
          GoYeLanguage.pcm: 'late · L{level}',
        },
        'outcomeHint': <GoYeLanguage, String>{
          GoYeLanguage.en: 'e.g. Prayed with her, she will come on Sunday',
          GoYeLanguage.yo: 'àpẹẹrẹ: A gbàdúrà pẹ̀lú rẹ̀, yóò wá ní Sunday',
          GoYeLanguage.ha: 'misali: Mun yi addu’a da ita, za ta zo Lahadi',
          GoYeLanguage.ig: 'dịka: Anyị kpere ekpere ya, ọ ga-abịa Sọnde',
          GoYeLanguage.fr: 'ex. Prié avec elle, elle viendra dimanche',
          GoYeLanguage.pcm: 'like: We pray with am, she go come Sunday',
        },
        'outcomeRequired': <GoYeLanguage, String>{
          GoYeLanguage.en: 'An outcome note is required.',
          GoYeLanguage.yo: 'Àkọsílẹ̀ àbájáde pọn dandan.',
          GoYeLanguage.ha: 'Ana buƙatar bayanin sakamako.',
          GoYeLanguage.ig: 'A chọrọ ndetu nsonaazụ.',
          GoYeLanguage.fr: 'Une note de résultat est obligatoire.',
          GoYeLanguage.pcm: 'You must write wetin happen.',
        },
        'whatHappened': <GoYeLanguage, String>{
          GoYeLanguage.en: 'What happened?',
          GoYeLanguage.yo: 'Kí ni ó ṣẹlẹ̀?',
          GoYeLanguage.ha: 'Me ya faru?',
          GoYeLanguage.ig: 'Gịnị mere?',
          GoYeLanguage.fr: "Que s'est-il passé ?",
          GoYeLanguage.pcm: 'Wetin happen?',
        },
        'markDone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Mark done',
          GoYeLanguage.yo: 'Sàmì sí parí',
          GoYeLanguage.ha: 'Yi alama an gama',
          GoYeLanguage.ig: 'Kaa akara emechara',
          GoYeLanguage.fr: 'Marquer terminé',
          GoYeLanguage.pcm: 'Mark am done',
        },
        'escalationFinished': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Escalation pass finished.',
          GoYeLanguage.yo: 'Ìgbégasókè ti parí.',
          GoYeLanguage.ha: 'An gama ɗagawa.',
          GoYeLanguage.ig: 'Mbulite agwụla.',
          GoYeLanguage.fr: 'Escalade terminée.',
          GoYeLanguage.pcm: 'Escalation don finish.',
        },
        'escalatedCount': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Escalated {count} reminder(s).',
          GoYeLanguage.yo: 'A gbé ìránnilétí {count} ga.',
          GoYeLanguage.ha: 'An ɗaga tunatarwa {count}.',
          GoYeLanguage.ig: 'Ebuliri ihe ncheta {count}.',
          GoYeLanguage.fr: '{count} rappel(s) escaladé(s).',
          GoYeLanguage.pcm: 'We escalate {count} reminder(s).',
        },

        // ------------------------------------------------------------ tracts
        'addTract': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Add a tract',
          GoYeLanguage.yo: 'Fi ìwé ìwàásù kún',
          GoYeLanguage.ha: 'Ƙara takarda',
          GoYeLanguage.ig: 'Tinye akwụkwọ',
          GoYeLanguage.fr: 'Ajouter un tract',
          GoYeLanguage.pcm: 'Add tract',
        },
        'newTract': <GoYeLanguage, String>{
          GoYeLanguage.en: 'New tract',
          GoYeLanguage.yo: 'Ìwé ìwàásù tuntun',
          GoYeLanguage.ha: 'Sabuwar takarda',
          GoYeLanguage.ig: 'Akwụkwọ ọhụrụ',
          GoYeLanguage.fr: 'Nouveau tract',
          GoYeLanguage.pcm: 'New tract',
        },
        'draft': <GoYeLanguage, String>{
          GoYeLanguage.en: 'draft',
          GoYeLanguage.yo: 'àkọ́kọ́',
          GoYeLanguage.ha: 'daftari',
          GoYeLanguage.ig: 'mpempe',
          GoYeLanguage.fr: 'brouillon',
          GoYeLanguage.pcm: 'draft',
        },
        'shares': <GoYeLanguage, String>{
          GoYeLanguage.en: 'shares',
          GoYeLanguage.yo: 'ìpín',
          GoYeLanguage.ha: 'rabawa',
          GoYeLanguage.ig: 'nkesa',
          GoYeLanguage.fr: 'partages',
          GoYeLanguage.pcm: 'shares',
        },
        'opens': <GoYeLanguage, String>{
          GoYeLanguage.en: 'opens',
          GoYeLanguage.yo: 'ìṣí',
          GoYeLanguage.ha: 'buɗewa',
          GoYeLanguage.ig: 'imeghe',
          GoYeLanguage.fr: 'ouvertures',
          GoYeLanguage.pcm: 'opens',
        },
        'openRate': <GoYeLanguage, String>{
          GoYeLanguage.en: 'open rate',
          GoYeLanguage.yo: 'ìwọ̀n ìṣí',
          GoYeLanguage.ha: 'adadin buɗewa',
          GoYeLanguage.ig: 'ọnụọgụ imeghe',
          GoYeLanguage.fr: "taux d'ouverture",
          GoYeLanguage.pcm: 'open rate',
        },
        'byChannel': <GoYeLanguage, String>{
          GoYeLanguage.en: 'By channel',
          GoYeLanguage.yo: 'Nípa ọ̀nà',
          GoYeLanguage.ha: 'Ta tasha',
          GoYeLanguage.ig: 'Site n’ụzọ',
          GoYeLanguage.fr: 'Par canal',
          GoYeLanguage.pcm: 'By channel',
        },
        'byTract': <GoYeLanguage, String>{
          GoYeLanguage.en: 'By tract',
          GoYeLanguage.yo: 'Nípa ìwé ìwàásù',
          GoYeLanguage.ha: 'Ta takarda',
          GoYeLanguage.ig: 'Site n’akwụkwọ',
          GoYeLanguage.fr: 'Par tract',
          GoYeLanguage.pcm: 'By tract',
        },
        'sharedOpened': <GoYeLanguage, String>{
          GoYeLanguage.en: '{shares} shared · {opens} opened',
          GoYeLanguage.yo: '{shares} pín · {opens} ṣí',
          GoYeLanguage.ha: '{shares} raba · {opens} buɗe',
          GoYeLanguage.ig: '{shares} kesara · {opens} meghere',
          GoYeLanguage.fr: '{shares} partagé(s) · {opens} ouvert(s)',
          GoYeLanguage.pcm: '{shares} share · {opens} open',
        },
        'couldNotLoadAnalytics': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load analytics.',
          GoYeLanguage.yo: 'Kò lè gbé ìṣirò wá.',
          GoYeLanguage.ha: 'An kasa ɗauko lissafi.',
          GoYeLanguage.ig: 'Enweghị ike ibute nyocha.',
          GoYeLanguage.fr: 'Impossible de charger les statistiques.',
          GoYeLanguage.pcm: 'We no fit load analytics.',
        },
        'sharesAndOpens': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Shares and opens',
          GoYeLanguage.yo: 'Ìpín àti ìṣí',
          GoYeLanguage.ha: 'Rabawa da buɗewa',
          GoYeLanguage.ig: 'Nkesa na imeghe',
          GoYeLanguage.fr: 'Partages et ouvertures',
          GoYeLanguage.pcm: 'Shares and opens',
        },
        'allLanguages': <GoYeLanguage, String>{
          GoYeLanguage.en: 'All languages',
          GoYeLanguage.yo: 'Gbogbo èdè',
          GoYeLanguage.ha: 'Duk harsuna',
          GoYeLanguage.ig: 'Asụsụ niile',
          GoYeLanguage.fr: 'Toutes les langues',
          GoYeLanguage.pcm: 'All languages',
        },
        'loadingLibrary': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Loading the library…',
          GoYeLanguage.yo: 'Ń gbé ilé-ìkàwé wá…',
          GoYeLanguage.ha: 'Ana ɗauko ɗakin karatu…',
          GoYeLanguage.ig: 'Na-ebu ọbá akwụkwọ…',
          GoYeLanguage.fr: 'Chargement de la bibliothèque…',
          GoYeLanguage.pcm: 'Dey load library…',
        },
        'couldNotLoadTracts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load tracts.',
          GoYeLanguage.yo: 'Kò lè gbé àwọn ìwé ìwàásù wá.',
          GoYeLanguage.ha: 'An kasa ɗauko takardu.',
          GoYeLanguage.ig: 'Enweghị ike ibute akwụkwọ.',
          GoYeLanguage.fr: 'Impossible de charger les tracts.',
          GoYeLanguage.pcm: 'We no fit load tracts.',
        },
        'noTractsLanguage': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No tracts in this language yet',
          GoYeLanguage.yo: 'Kò sí ìwé ìwàásù ní èdè yìí',
          GoYeLanguage.ha: 'Babu takardu a wannan harshen tukuna',
          GoYeLanguage.ig: 'Enweghị akwụkwọ n’asụsụ a',
          GoYeLanguage.fr: 'Aucun tract dans cette langue',
          GoYeLanguage.pcm: 'No tracts for this language yet',
        },
        'uploadFirstTract': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Upload the first tract: text, slides, or a video link.',
          GoYeLanguage.yo:
              'Gbé ìwé ìwàásù àkọ́kọ́ sókè: ọ̀rọ̀, àwòrán tàbí línkì fídíò.',
          GoYeLanguage.ha:
              'Loda takarda ta farko: rubutu, hotuna, ko hanyar bidiyo.',
          GoYeLanguage.ig:
              'Bulite akwụkwọ mbụ: ederede, ihe nkiri, ma ọ bụ njikọ vidiyo.',
          GoYeLanguage.fr:
              'Ajoutez le premier tract : texte, diapositives ou lien vidéo.',
          GoYeLanguage.pcm:
              'Upload the first tract: text, slides, or video link.',
        },
        'adminNotPublished': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Your Admin has not published one for this language yet.',
          GoYeLanguage.yo: 'Alákóso rẹ kò tíì tẹ èyí jáde ní èdè yìí.',
          GoYeLanguage.ha: 'Admin ɗinka bai wallafa ɗaya a wannan harshe ba tukuna.',
          GoYeLanguage.ig: 'Onye nchịkwa gị ebipụtabeghị nke a n’asụsụ a.',
          GoYeLanguage.fr:
              'Votre admin n’en a pas encore publié dans cette langue.',
          GoYeLanguage.pcm: 'Your Admin never publish one for this language yet.',
        },
        'tractTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Title',
          GoYeLanguage.yo: 'Àkọlé',
          GoYeLanguage.ha: 'Take',
          GoYeLanguage.ig: 'Isiokwu',
          GoYeLanguage.fr: 'Titre',
          GoYeLanguage.pcm: 'Title',
        },
        'tractTitleEmpty': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Give the tract a title people will recognise.',
          GoYeLanguage.yo: 'Fún ìwé ìwàásù náà ní àkọlé tí ènìyàn yóò dá mọ̀.',
          GoYeLanguage.ha: 'Ba takardar suna da mutane za su gane.',
          GoYeLanguage.ig: 'Nye akwụkwọ a isiokwu ndị mmadụ ga-amata.',
          GoYeLanguage.fr: 'Donnez au tract un titre reconnaissable.',
          GoYeLanguage.pcm: 'Give the tract title wey people go sabi.',
        },
        'tractTextEmpty': <GoYeLanguage, String>{
          GoYeLanguage.en: 'A text tract needs its words.',
          GoYeLanguage.yo: 'Ìwé ìwàásù ọ̀rọ̀ nílò àwọn ọ̀rọ̀ rẹ̀.',
          GoYeLanguage.ha: 'Takardar rubutu tana buƙatar kalmominta.',
          GoYeLanguage.ig: 'Akwụkwọ ederede chọrọ okwu ya.',
          GoYeLanguage.fr: 'Un tract texte a besoin de son texte.',
          GoYeLanguage.pcm: 'Text tract need im words.',
        },
        'textFormat': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Text',
          GoYeLanguage.yo: 'Ọ̀rọ̀',
          GoYeLanguage.ha: 'Rubutu',
          GoYeLanguage.ig: 'Ederede',
          GoYeLanguage.fr: 'Texte',
          GoYeLanguage.pcm: 'Text',
        },
        'format': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Format',
          GoYeLanguage.yo: 'Ìlànà',
          GoYeLanguage.ha: 'Tsari',
          GoYeLanguage.ig: 'Ụdị',
          GoYeLanguage.fr: 'Format',
          GoYeLanguage.pcm: 'Format',
        },
        'slides': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Slides',
          GoYeLanguage.yo: 'Àwòrán',
          GoYeLanguage.ha: 'Hotuna',
          GoYeLanguage.ig: 'Ihe nkiri',
          GoYeLanguage.fr: 'Diapositives',
          GoYeLanguage.pcm: 'Slides',
        },
        'video': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Video',
          GoYeLanguage.yo: 'Fídíò',
          GoYeLanguage.ha: 'Bidiyo',
          GoYeLanguage.ig: 'Vidiyo',
          GoYeLanguage.fr: 'Vidéo',
          GoYeLanguage.pcm: 'Video',
        },
        'videoLink': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Video link (YouTube, Vimeo…)',
          GoYeLanguage.yo: 'Línkì fídíò (YouTube, Vimeo…)',
          GoYeLanguage.ha: 'Hanyar bidiyo (YouTube, Vimeo…)',
          GoYeLanguage.ig: 'Njikọ vidiyo (YouTube, Vimeo…)',
          GoYeLanguage.fr: 'Lien vidéo (YouTube, Vimeo…)',
          GoYeLanguage.pcm: 'Video link (YouTube, Vimeo…)',
        },
        'slidesLink': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Slides link (Google Slides, PDF…)',
          GoYeLanguage.yo: 'Línkì àwòrán (Google Slides, PDF…)',
          GoYeLanguage.ha: 'Hanyar hotuna (Google Slides, PDF…)',
          GoYeLanguage.ig: 'Njikọ ihe nkiri (Google Slides, PDF…)',
          GoYeLanguage.fr: 'Lien des diapositives (Google Slides, PDF…)',
          GoYeLanguage.pcm: 'Slides link (Google Slides, PDF…)',
        },
        'optionalForText': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Optional for a text tract',
          GoYeLanguage.yo: 'Kò pọn dandan fún ìwé ọ̀rọ̀',
          GoYeLanguage.ha: 'Na zaɓi ga takardar rubutu',
          GoYeLanguage.ig: 'Ọ bụghị mmanye maka akwụkwọ ederede',
          GoYeLanguage.fr: 'Facultatif pour un tract texte',
          GoYeLanguage.pcm: 'No be must for text tract',
        },
        'requiredOpensLink': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Required — the app opens this link',
          GoYeLanguage.yo: 'Pọn dandan — app náà yóò ṣí línkì yìí',
          GoYeLanguage.ha: 'Ana buƙata — app ɗin zai buɗe wannan hanyar',
          GoYeLanguage.ig: 'A chọrọ ya — ngwa ahụ ga-emeghe njikọ a',
          GoYeLanguage.fr: 'Obligatoire — l’application ouvre ce lien',
          GoYeLanguage.pcm: 'Must — the app go open this link',
        },
        'textMessage': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Text (the message itself, or a summary)',
          GoYeLanguage.yo: 'Ọ̀rọ̀ (ìfiránṣẹ́ fúnra rẹ̀, tàbí àkópọ̀)',
          GoYeLanguage.ha: 'Rubutu (saƙon kansa, ko taƙaitawa)',
          GoYeLanguage.ig: 'Ederede (ozi ahụ, ma ọ bụ nchịkọta)',
          GoYeLanguage.fr: 'Texte (le message lui-même ou un résumé)',
          GoYeLanguage.pcm: 'Text (the message itself, or summary)',
        },
        'publishImmediately': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Publish immediately',
          GoYeLanguage.yo: 'Tẹ̀ jáde ní kété',
          GoYeLanguage.ha: 'Wallafa nan take',
          GoYeLanguage.ig: 'Bipụta ozugbo',
          GoYeLanguage.fr: 'Publier immédiatement',
          GoYeLanguage.pcm: 'Publish am now',
        },
        'publishedEverywhere': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Published tracts appear in every leader’s library.',
          GoYeLanguage.yo: 'Àwọn ìwé tí a tẹ̀ jáde yóò farahàn ní ilé-ìkàwé gbogbo aṣáájú.',
          GoYeLanguage.ha: 'Takardun da aka wallafa suna bayyana a ɗakin karatun kowane shugaba.',
          GoYeLanguage.ig: 'Akwụkwọ ebipụtara na-apụta n’ọbá akwụkwọ onye ndu ọ bụla.',
          GoYeLanguage.fr:
              'Les tracts publiés apparaissent dans la bibliothèque de chaque responsable.',
          GoYeLanguage.pcm:
              'Published tracts go show for every leader library.',
        },
        'saveTract': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Save tract',
          GoYeLanguage.yo: 'Fi ìwé ìwàásù pamọ́',
          GoYeLanguage.ha: 'Ajiye takarda',
          GoYeLanguage.ig: 'Chekwaa akwụkwọ',
          GoYeLanguage.fr: 'Enregistrer le tract',
          GoYeLanguage.pcm: 'Save tract',
        },
        'share': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Share',
          GoYeLanguage.yo: 'Pín',
          GoYeLanguage.ha: 'Raba',
          GoYeLanguage.ig: 'Kesaa',
          GoYeLanguage.fr: 'Partager',
          GoYeLanguage.pcm: 'Share',
        },
        'shareToWhatsapp': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Share to WhatsApp',
          GoYeLanguage.yo: 'Pín sí WhatsApp',
          GoYeLanguage.ha: 'Raba zuwa WhatsApp',
          GoYeLanguage.ig: 'Kesaa na WhatsApp',
          GoYeLanguage.fr: 'Partager sur WhatsApp',
          GoYeLanguage.pcm: 'Share to WhatsApp',
        },
        'shareBySms': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Share by SMS',
          GoYeLanguage.yo: 'Pín ní SMS',
          GoYeLanguage.ha: 'Raba ta SMS',
          GoYeLanguage.ig: 'Kesaa site na SMS',
          GoYeLanguage.fr: 'Partager par SMS',
          GoYeLanguage.pcm: 'Share by SMS',
        },
        'whatsapp': <GoYeLanguage, String>{
          GoYeLanguage.en: 'WhatsApp',
          GoYeLanguage.yo: 'WhatsApp',
          GoYeLanguage.ha: 'WhatsApp',
          GoYeLanguage.ig: 'WhatsApp',
          GoYeLanguage.fr: 'WhatsApp',
          GoYeLanguage.pcm: 'WhatsApp',
        },
        'readyToPaste': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Ready to paste into {channel}:',
          GoYeLanguage.yo: 'Ṣetán fún fífi mọ́ {channel}:',
          GoYeLanguage.ha: 'A shirye don liƙawa a {channel}:',
          GoYeLanguage.ig: 'Dị njikere ịbunye na {channel}:',
          GoYeLanguage.fr: 'Prêt à coller dans {channel} :',
          GoYeLanguage.pcm: 'Ready to paste inside {channel}:',
        },
        'linkUnique': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The link is unique, so opens are counted.',
          GoYeLanguage.yo: 'Línkì náà yàtọ̀, nítorí náà a ń ka ìṣí.',
          GoYeLanguage.ha: 'Hanyar ta musamman ce, don haka ana lissafin buɗewa.',
          GoYeLanguage.ig: 'Njikọ a pụrụ iche, ya mere a na-agụ imeghe.',
          GoYeLanguage.fr: 'Le lien est unique, donc les ouvertures sont comptées.',
          GoYeLanguage.pcm: 'The link dey unique, so we dey count opens.',
        },
        'copyAgain': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Copy again',
          GoYeLanguage.yo: 'Dà kọ́',
          GoYeLanguage.ha: 'Kwafi kuma',
          GoYeLanguage.ig: 'Detuo ọzọ',
          GoYeLanguage.fr: 'Copier à nouveau',
          GoYeLanguage.pcm: 'Copy again',
        },
        'couldNotPrepareMessage': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not prepare the message: {error}',
          GoYeLanguage.yo: 'Kò lè múra ìfiránṣẹ́ sílẹ̀: {error}',
          GoYeLanguage.ha: 'An kasa shirya saƙon: {error}',
          GoYeLanguage.ig: 'Enweghị ike ịkwadebe ozi: {error}',
          GoYeLanguage.fr: 'Impossible de préparer le message : {error}',
          GoYeLanguage.pcm: 'We no fit prepare the message: {error}',
        },
        'unpublish': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Unpublish',
          GoYeLanguage.yo: 'Yọ kúrò nínú ìtẹ̀jáde',
          GoYeLanguage.ha: 'Cire daga wallafawa',
          GoYeLanguage.ig: 'Wepụ na mbipụta',
          GoYeLanguage.fr: 'Dépublier',
          GoYeLanguage.pcm: 'Unpublish',
        },
        'publish': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Publish',
          GoYeLanguage.yo: 'Tẹ̀ jáde',
          GoYeLanguage.ha: 'Wallafa',
          GoYeLanguage.ig: 'Bipụta',
          GoYeLanguage.fr: 'Publier',
          GoYeLanguage.pcm: 'Publish',
        },
        'sharingThatWorks': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Sharing that works',
          GoYeLanguage.yo: 'Ìpín tí ó ń ṣiṣẹ́',
          GoYeLanguage.ha: 'Rabawa mai aiki',
          GoYeLanguage.ig: 'Nkesa na-arụ ọrụ',
          GoYeLanguage.fr: 'Un partage qui fonctionne',
          GoYeLanguage.pcm: 'Sharing wey dey work',
        },
        'shareIsUniqueLink': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'A share is a unique link; an open is somebody loading it. That is '
              'how we know which tract is reaching people.',
          GoYeLanguage.yo:
              'Ìpín ni línkì tí ó yàtọ̀; ìṣí ni ẹnìkan tí ó gbé e wọ̀. '
              'Bẹ́ẹ̀ ni a fi mọ̀ èyí tí ó ń dé ọ̀dọ̀ ènìyàn.',
          GoYeLanguage.ha:
              'Raba ita ce hanyar musamman; buɗewa shine wani yana buɗe ta. '
              'Haka muke sanin wace takarda take isa ga mutane.',
          GoYeLanguage.ig:
              'Nkesa bụ njikọ pụrụ iche; imeghe bụ mmadụ na-ebufe ya. '
              'Otú ahụ ka anyị si mara akwụkwọ nke na-erute ndị mmadụ.',
          GoYeLanguage.fr:
              'Un partage est un lien unique ; une ouverture, quelqu’un qui l’a '
              'chargé. C’est ainsi que nous savons quel tract atteint les gens.',
          GoYeLanguage.pcm:
              'Share na unique link; open na when person load am. '
              'Na so we dey know which tract dey reach people.',
        },

        // ------------------------------------------------------------ dashboard
        'noteRegisteredHere': <GoYeLanguage, String>{
          GoYeLanguage.en: 'registered directly here',
          GoYeLanguage.yo: 'a forúkọ wọn síbí tààrà',
          GoYeLanguage.ha: 'an yi rijista kai tsaye a nan',
          GoYeLanguage.ig: 'edebanyere aha ebe a ozugbo',
          GoYeLanguage.fr: 'enregistrés directement ici',
          GoYeLanguage.pcm: 'we register dem here directly',
        },
        'noteUnitAndBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'this unit + every level under it',
          GoYeLanguage.yo: 'ẹ̀ka yìí + gbogbo ìpele tó wà nísàlẹ̀',
          GoYeLanguage.ha: 'wannan rukuni + kowane mataki a ƙasa',
          GoYeLanguage.ig: 'ngalaba a + ọkwa ọ bụla dị n’okpuru',
          GoYeLanguage.fr: 'cette unité + tous les niveaux en dessous',
          GoYeLanguage.pcm: 'this unit + every level under am',
        },
        'noteOnRegister': <GoYeLanguage, String>{
          GoYeLanguage.en: 'on this unit’s register',
          GoYeLanguage.yo: 'nínú ìwé ẹ̀ka yìí',
          GoYeLanguage.ha: 'a rijistar wannan rukunin',
          GoYeLanguage.ig: 'na ndekọ ngalaba a',
          GoYeLanguage.fr: 'sur le registre de cette unité',
          GoYeLanguage.pcm: 'for this unit register',
        },
        'noteRolledUp': <GoYeLanguage, String>{
          GoYeLanguage.en: 'rolled up through the hierarchy',
          GoYeLanguage.yo: 'a kó jọ látorí ìtòlẹ́sẹẹsẹ',
          GoYeLanguage.ha: 'an tattara ta hanyar tsari',
          GoYeLanguage.ig: 'a chịkọtara site n’usoro ọkwa',
          GoYeLanguage.fr: 'cumulés dans toute la hiérarchie',
          GoYeLanguage.pcm: 'we join everything from the hierarchy',
        },
        'noteRemindersOnTime': <GoYeLanguage, String>{
          GoYeLanguage.en: 'reminders done on time',
          GoYeLanguage.yo: 'ìránnilétí tí a parí lákòókò',
          GoYeLanguage.ha: 'tunatarwa da aka gama a kan lokaci',
          GoYeLanguage.ig: 'ihe ncheta emechara n’oge',
          GoYeLanguage.fr: 'rappels faits à temps',
          GoYeLanguage.pcm: 'reminders wey we do on time',
        },
        'noteShareOfConverts': <GoYeLanguage, String>{
          GoYeLanguage.en: 'share of all converts',
          GoYeLanguage.yo: 'ìpín nínú gbogbo àwọn tó yí padà',
          GoYeLanguage.ha: 'kaso daga dukan masu juyawa',
          GoYeLanguage.ig: 'pasent nke ndị tụgharịrị niile',
          GoYeLanguage.fr: 'part de tous les convertis',
          GoYeLanguage.pcm: 'share among all converts',
        },
        'noteSettledInParish': <GoYeLanguage, String>{
          GoYeLanguage.en: 'settled in a parish',
          GoYeLanguage.yo: 'ó ti gbé kalẹ̀ ní parish',
          GoYeLanguage.ha: 'sun zauna a parish',
          GoYeLanguage.ig: 'haziri na parish',
          GoYeLanguage.fr: 'installés dans une paroisse',
          GoYeLanguage.pcm: 'dem don settle inside parish',
        },
        'noteNoContact7': <GoYeLanguage, String>{
          GoYeLanguage.en: 'no contact after 7 days',
          GoYeLanguage.yo: 'kò sí ìkànni lẹ́yìn ọjọ́ 7',
          GoYeLanguage.ha: 'babu tuntuɓa bayan kwana 7',
          GoYeLanguage.ig: 'enweghị kpọtụrụ mgbe ụbọchị 7 gasịrị',
          GoYeLanguage.fr: 'aucun contact après 7 jours',
          GoYeLanguage.pcm: 'nobody reach dem after 7 days',
        },
        'ownAndBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: '{level} · own and including everything below',
          GoYeLanguage.yo: '{level} · tẹ̀gùn àti gbogbo èyí tó wà nísàlẹ̀',
          GoYeLanguage.ha: '{level} · naka da duk abin da ke ƙasa',
          GoYeLanguage.ig: '{level} · nke gị na ihe niile dị n’okpuru',
          GoYeLanguage.fr: '{level} · directs et niveaux inférieurs inclus',
          GoYeLanguage.pcm: '{level} · your own join everything below',
        },
        'tapToDrillDown': <GoYeLanguage, String>{
          GoYeLanguage.en: 'tap to drill down',
          GoYeLanguage.yo: 'tẹ fún àlàyé síi',
          GoYeLanguage.ha: 'danna don ƙarin bayani',
          GoYeLanguage.ig: 'pịa maka nkọwa ọzọ',
          GoYeLanguage.fr: 'touchez pour détailler',
          GoYeLanguage.pcm: 'tap to open am',
        },
        'ownCount': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} own',
          GoYeLanguage.yo: '{count} tẹ̀gùn',
          GoYeLanguage.ha: '{count} naka',
          GoYeLanguage.ig: '{count} nke gị',
          GoYeLanguage.fr: '{count} directs',
          GoYeLanguage.pcm: '{count} your own',
        },
        'csv': <GoYeLanguage, String>{
          GoYeLanguage.en: 'CSV',
          GoYeLanguage.yo: 'CSV',
          GoYeLanguage.ha: 'CSV',
          GoYeLanguage.ig: 'CSV',
          GoYeLanguage.fr: 'CSV',
          GoYeLanguage.pcm: 'CSV',
        },
        'excel': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Excel',
          GoYeLanguage.yo: 'Excel',
          GoYeLanguage.ha: 'Excel',
          GoYeLanguage.ig: 'Excel',
          GoYeLanguage.fr: 'Excel',
          GoYeLanguage.pcm: 'Excel',
        },
        'exportCsvOrExcel': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Export (CSV or Excel)',
          GoYeLanguage.yo: 'Gbé jáde (CSV tàbí Excel)',
          GoYeLanguage.ha: 'Fitar da (CSV ko Excel)',
          GoYeLanguage.ig: 'Bupụta (CSV ma ọ bụ Excel)',
          GoYeLanguage.fr: 'Exporter (CSV ou Excel)',
          GoYeLanguage.pcm: 'Export (CSV or Excel)',
        },
        'counting': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Counting…',
          GoYeLanguage.yo: 'Ń kà…',
          GoYeLanguage.ha: 'Ana ƙirgawa…',
          GoYeLanguage.ig: 'Na-agụ…',
          GoYeLanguage.fr: 'Comptage…',
          GoYeLanguage.pcm: 'Dey count…',
        },
        'couldNotLoadDashboard': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load your dashboard.',
          GoYeLanguage.yo: 'Kò lè gbé pátákó ìṣàkóso rẹ wá.',
          GoYeLanguage.ha: 'An kasa ɗauko dashbod ɗinka.',
          GoYeLanguage.ig: 'Enweghị ike ibute dashboọdụ gị.',
          GoYeLanguage.fr: 'Impossible de charger votre tableau de bord.',
          GoYeLanguage.pcm: 'We no fit load your dashboard.',
        },
        'convertsOwn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Converts (own)',
          GoYeLanguage.yo: 'Àwọn tí ó yí padà (tẹ̀gùn)',
          GoYeLanguage.ha: 'Masu juyawa (nawa)',
          GoYeLanguage.ig: 'Ndị tụgharịrị (nke anyị)',
          GoYeLanguage.fr: 'Convertis (directs)',
          GoYeLanguage.pcm: 'Converts (wey dey here)',
        },
        'convertsWithBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Converts (with below)',
          GoYeLanguage.yo: 'Àwọn tí ó yí padà (pẹ̀lú èyí tí ó wà nísàlẹ̀)',
          GoYeLanguage.ha: 'Masu juyawa (da na ƙasa)',
          GoYeLanguage.ig: 'Ndị tụgharịrị (tinyere nke dị n’okpuru)',
          GoYeLanguage.fr: 'Convertis (avec les niveaux inférieurs)',
          GoYeLanguage.pcm: 'Converts (join everything below)',
        },
        'membersOwn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Members (own)',
          GoYeLanguage.yo: 'Àwọn ọmọ ẹgbẹ́ (tẹ̀gùn)',
          GoYeLanguage.ha: 'Mambobi (nawa)',
          GoYeLanguage.ig: 'Ndị otu (nke anyị)',
          GoYeLanguage.fr: 'Membres (directs)',
          GoYeLanguage.pcm: 'Members (wey dey here)',
        },
        'membersWithBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Members (with below)',
          GoYeLanguage.yo: 'Àwọn ọmọ ẹgbẹ́ (pẹ̀lú èyí tí ó wà nísàlẹ̀)',
          GoYeLanguage.ha: 'Mambobi (da na ƙasa)',
          GoYeLanguage.ig: 'Ndị otu (tinyere nke dị n’okpuru)',
          GoYeLanguage.fr: 'Membres (avec les niveaux inférieurs)',
          GoYeLanguage.pcm: 'Members (join everything below)',
        },
        'newThisWeek': <GoYeLanguage, String>{
          GoYeLanguage.en: 'New this week',
          GoYeLanguage.yo: 'Tuntun lọ́sẹ̀ yìí',
          GoYeLanguage.ha: 'Sabbi wannan makon',
          GoYeLanguage.ig: 'Ndị ọhụrụ izu a',
          GoYeLanguage.fr: 'Nouveaux cette semaine',
          GoYeLanguage.pcm: 'New this week',
        },
        'newThisMonth': <GoYeLanguage, String>{
          GoYeLanguage.en: 'New this month',
          GoYeLanguage.yo: 'Tuntun lóṣù yìí',
          GoYeLanguage.ha: 'Sabbi wannan watan',
          GoYeLanguage.ig: 'Ndị ọhụrụ ọnwa a',
          GoYeLanguage.fr: 'Nouveaux ce mois-ci',
          GoYeLanguage.pcm: 'New this month',
        },
        'contacted24h': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Contacted < 24 h',
          GoYeLanguage.yo: 'A kàn sí < wákàtí 24',
          GoYeLanguage.ha: 'An tuntuɓa < awa 24',
          GoYeLanguage.ig: 'Akpọtụrụ < awa 24',
          GoYeLanguage.fr: 'Contactés < 24 h',
          GoYeLanguage.pcm: 'We reach them < 24 h',
        },
        'day1OnTime': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Day 1 call made in time',
          GoYeLanguage.yo: 'Ìpè Ọjọ́ 1 ní àkókò',
          GoYeLanguage.ha: 'Kiran Rana 1 cikin lokaci',
          GoYeLanguage.ig: 'Oku ụbọchị 1 n’oge',
          GoYeLanguage.fr: 'Appel du jour 1 à temps',
          GoYeLanguage.pcm: 'Day 1 call wey we make on time',
        },
        'followupCompletion': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Follow-up completion',
          GoYeLanguage.yo: 'Ìparí ìtọ́jú',
          GoYeLanguage.ha: 'Kammala bibiya',
          GoYeLanguage.ig: 'Mmecha nlekọta',
          GoYeLanguage.fr: 'Suivi terminé',
          GoYeLanguage.pcm: 'Follow-up wey finish',
        },
        'baptised': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Baptised',
          GoYeLanguage.yo: 'Tí a ṣe ìrìbọmi',
          GoYeLanguage.ha: 'An yi baftisma',
          GoYeLanguage.ig: 'E mere baptizim',
          GoYeLanguage.fr: 'Baptisés',
          GoYeLanguage.pcm: 'Baptised',
        },
        'planted': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Planted',
          GoYeLanguage.yo: 'Tí a gbìn',
          GoYeLanguage.ha: 'An dasa',
          GoYeLanguage.ig: 'E kụrụ',
          GoYeLanguage.fr: 'Plantés',
          GoYeLanguage.pcm: 'Planted',
        },
        'neglected': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Neglected',
          GoYeLanguage.yo: 'Tí a gbàgbé',
          GoYeLanguage.ha: 'Waɗanda aka manta',
          GoYeLanguage.ig: 'Ndị e chefuru',
          GoYeLanguage.fr: 'Négligés',
          GoYeLanguage.pcm: 'People wey we forget',
        },
        'tractsShared': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Tracts shared',
          GoYeLanguage.yo: 'Ìwé ìwàásù tí a pín',
          GoYeLanguage.ha: 'Takardun da aka raba',
          GoYeLanguage.ig: 'Akwụkwọ e kesara',
          GoYeLanguage.fr: 'Tracts partagés',
          GoYeLanguage.pcm: 'Tracts we share',
        },
        'convertJourney': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The convert journey',
          GoYeLanguage.yo: 'Ìrìnàjò ẹni tí ó yí padà',
          GoYeLanguage.ha: 'Tafiyar mai juyawa',
          GoYeLanguage.ig: 'Njem onye tụgharịrị',
          GoYeLanguage.fr: 'Le parcours du converti',
          GoYeLanguage.pcm: 'The convert journey',
        },
        'tapStageToList': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Tap a stage to see those people in the list.',
          GoYeLanguage.yo: 'Tẹ ìpele kan láti rí àwọn ènìyàn náà nínú àkọsílẹ̀.',
          GoYeLanguage.ha: 'Danna mataki don gan waɗannan mutane a jerin.',
          GoYeLanguage.ig: 'Pịa ọkwa iji hụ ndị ahụ na ndepụta.',
          GoYeLanguage.fr: 'Touchez une étape pour voir ces personnes.',
          GoYeLanguage.pcm: 'Tap one stage to see the people for the list.',
        },
        'loadingLevelsBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Loading the levels below…',
          GoYeLanguage.yo: 'Ń gbé àwọn ìpele tí ó wà nísàlẹ̀ wá…',
          GoYeLanguage.ha: 'Ana ɗauko matakan da ke ƙasa…',
          GoYeLanguage.ig: 'Na-ebu ọkwa ndị dị n’okpuru…',
          GoYeLanguage.fr: 'Chargement des niveaux inférieurs…',
          GoYeLanguage.pcm: 'Dey load the levels below…',
        },
        'couldNotLoadChildUnits': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load child units.',
          GoYeLanguage.yo: 'Kò lè gbé àwọn ẹ̀ka ọmọ wá.',
          GoYeLanguage.ha: 'An kasa ɗauko ƙananan rukunoni.',
          GoYeLanguage.ig: 'Enweghị ike ibute ngalaba ndị dị n’okpuru.',
          GoYeLanguage.fr: 'Impossible de charger les unités enfants.',
          GoYeLanguage.pcm: 'We no fit load child units.',
        },
        'levelsBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The levels below',
          GoYeLanguage.yo: 'Àwọn ìpele tí ó wà nísàlẹ̀',
          GoYeLanguage.ha: 'Matakan da ke ƙasa',
          GoYeLanguage.ig: 'Ọkwa ndị dị n’okpuru',
          GoYeLanguage.fr: 'Les niveaux inférieurs',
          GoYeLanguage.pcm: 'The levels below',
        },
        'deeperLevelsBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Deeper levels below',
          GoYeLanguage.yo: 'Àwọn ìpele tí ó jinlẹ̀ sí i nísàlẹ̀',
          GoYeLanguage.ha: 'Matakai masu zurfi a ƙasa',
          GoYeLanguage.ig: 'Ọkwa ndị dị n’okpuru',
          GoYeLanguage.fr: 'Niveaux inférieurs plus profonds',
          GoYeLanguage.pcm: 'Deeper levels wey dey below',
        },
        'totalOfLevelsBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Total of the levels below',
          GoYeLanguage.yo: 'Àpapọ̀ àwọn ìpele tí ó wà nísàlẹ̀',
          GoYeLanguage.ha: 'Jimillar matakan da ke ƙasa',
          GoYeLanguage.ig: 'Mkpokọta ọkwa ndị dị n’okpuru',
          GoYeLanguage.fr: 'Total des niveaux inférieurs',
          GoYeLanguage.pcm: 'Total of the levels wey dey below',
        },
        'registeredHere': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Registered here',
          GoYeLanguage.yo: 'A forúkọ sílẹ̀ níbí',
          GoYeLanguage.ha: 'An yi rajista a nan',
          GoYeLanguage.ig: 'Edebara aha ebe a',
          GoYeLanguage.fr: 'Enregistrés ici',
          GoYeLanguage.pcm: 'We register am here',
        },
        'total': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Total',
          GoYeLanguage.yo: 'Àpapọ̀',
          GoYeLanguage.ha: 'Jimillar',
          GoYeLanguage.ig: 'Mkpokọta',
          GoYeLanguage.fr: 'Total',
          GoYeLanguage.pcm: 'Total',
        },
        'couldNotSaveFile': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not save the file: {error}',
          GoYeLanguage.yo: 'Kò lè fi fáìlì náà pamọ́: {error}',
          GoYeLanguage.ha: 'An kasa ajiye fayil ɗin: {error}',
          GoYeLanguage.ig: 'Enweghị ike ichekwa faịlụ ahụ: {error}',
          GoYeLanguage.fr: 'Impossible d’enregistrer le fichier : {error}',
          GoYeLanguage.pcm: 'We no fit save the file: {error}',
        },
        'export': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Export',
          GoYeLanguage.yo: 'Gbé jáde',
          GoYeLanguage.ha: 'Fitar da',
          GoYeLanguage.ig: 'Bupụta',
          GoYeLanguage.fr: 'Exporter',
          GoYeLanguage.pcm: 'Export',
        },
        'everyRowYouMaySee': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Every row you may see: own and including everything below.',
          GoYeLanguage.yo:
              'Gbogbo ìlà tí ìwọ lè rí: tẹ̀gùn àti gbogbo èyí tí ó wà nísàlẹ̀.',
          GoYeLanguage.ha:
              'Kowane layi da za ka iya gani: naka da duk abin da ke ƙasa.',
          GoYeLanguage.ig:
              'Ahịrị ọ bụla ị nwere ike ịhụ: nke gị na ihe niile dị n’okpuru.',
          GoYeLanguage.fr:
              'Chaque ligne visible : la vôtre et tout ce qui est en dessous.',
          GoYeLanguage.pcm:
              'Every row you fit see: your own and everything below.',
        },
        'saved': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Saved:',
          GoYeLanguage.yo: 'A ti fi pamọ́:',
          GoYeLanguage.ha: 'An ajiye:',
          GoYeLanguage.ig: 'Echekwara:',
          GoYeLanguage.fr: 'Enregistré :',
          GoYeLanguage.pcm: 'We save am:',
        },
        'adminGrandTotal': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Admin sees the grand total. The table above compares the countries.',
          GoYeLanguage.yo:
              'Alákóso ń rí àpapọ̀ gbogbo. Tébù tí ó wà lókè ń fi àwọn orílẹ̀-èdè '
              'ṣe àfiwé.',
          GoYeLanguage.ha:
              'Admin yana gan jimillar duka. Teburin da ke sama yana kwatanta '
              'ƙasashe.',
          GoYeLanguage.ig:
              'Onye nchịkwa na-ahụ mkpokọta sara mbara. Tebụl dị n’elu na-atụnye '
              'mba.',
          GoYeLanguage.fr:
              'L’admin voit le total global. Le tableau ci-dessus compare les pays.',
          GoYeLanguage.pcm:
              'Admin dey see the whole total. The table on top dey compare the countries.',
        },
        'yourUnitAndBelow': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Your unit and everything beneath it — never a sibling or a parent.',
          GoYeLanguage.yo:
              'Ẹ̀ka rẹ àti gbogbo èyí tí ó wà nísàlẹ̀ — kì í ṣe ẹ̀ka ẹgbẹ́ tàbí '
              'òbí.',
          GoYeLanguage.ha:
              'Rukuninka da duk abin da ke ƙasa — ba ɗan’uwa ko iyaye ba.',
          GoYeLanguage.ig:
              'Ngalaba gị na ihe niile dị n’okpuru ya — ọ bụghị nke otu ọzọ ma ọ '
              'bụ nna.',
          GoYeLanguage.fr:
              'Votre unité et tout ce qui est en dessous — jamais une unité sœur '
              'ou parente.',
          GoYeLanguage.pcm:
              'Your unit and everything under am — no sibling, no parent.',
        },
        'exportThisUnitAndBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Export this unit and everything below it',
          GoYeLanguage.yo: 'Gbé ẹ̀ka yìí àti gbogbo èyí tí ó wà nísàlẹ̀ jáde',
          GoYeLanguage.ha: 'Fitar da wannan rukuni da duk abin da ke ƙasa',
          GoYeLanguage.ig: 'Bupụta ngalaba a na ihe niile dị n’okpuru ya',
          GoYeLanguage.fr: 'Exporter cette unité et tout ce qui est en dessous',
          GoYeLanguage.pcm: 'Export this unit and everything below am',
        },
        'convertsBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} converts below',
          GoYeLanguage.yo: '{count} ẹni tó yí padà nísàlẹ̀',
          GoYeLanguage.ha: '{count} masu juyawa a ƙasa',
          GoYeLanguage.ig: '{count} ndị tụgharịrị n’okpuru',
          GoYeLanguage.fr: '{count} convertis en dessous',
          GoYeLanguage.pcm: '{count} converts below',
        },
        'couldNotLoadUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load this unit.',
          GoYeLanguage.yo: 'Kò lè gbé ẹ̀ka yìí wá.',
          GoYeLanguage.ha: 'An kasa ɗauko wannan rukuni.',
          GoYeLanguage.ig: 'Enweghị ike ibute ngalaba a.',
          GoYeLanguage.fr: 'Impossible de charger cette unité.',
          GoYeLanguage.pcm: 'We no fit load this unit.',
        },

        // ------------------------------------------------------------ units
        'addUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Add a unit',
          GoYeLanguage.yo: 'Fi ẹ̀ka kún',
          GoYeLanguage.ha: 'Ƙara rukuni',
          GoYeLanguage.ig: 'Tinye ngalaba',
          GoYeLanguage.fr: 'Ajouter une unité',
          GoYeLanguage.pcm: 'Add unit',
        },
        'editUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Edit unit',
          GoYeLanguage.yo: 'Ṣàtúnṣe ẹ̀ka',
          GoYeLanguage.ha: 'Gyara rukuni',
          GoYeLanguage.ig: 'Dezie ngalaba',
          GoYeLanguage.fr: 'Modifier l’unité',
          GoYeLanguage.pcm: 'Edit unit',
        },
        'unitCode': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Code (optional)',
          GoYeLanguage.yo: 'Kóòdù (kò pọn dandan)',
          GoYeLanguage.ha: 'Lambar (na zaɓi)',
          GoYeLanguage.ig: 'Koodu (ọ bụghị mmanye)',
          GoYeLanguage.fr: 'Code (facultatif)',
          GoYeLanguage.pcm: 'Code (no be must)',
        },
        'unitName': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Name',
          GoYeLanguage.yo: 'Orúkọ',
          GoYeLanguage.ha: 'Suna',
          GoYeLanguage.ig: 'Aha',
          GoYeLanguage.fr: 'Nom',
          GoYeLanguage.pcm: 'Name',
        },
        'noLeader': <GoYeLanguage, String>{
          GoYeLanguage.en: 'no leader',
          GoYeLanguage.yo: 'kò sí aṣáájú',
          GoYeLanguage.ha: 'babu shugaba',
          GoYeLanguage.ig: 'enweghị onye ndu',
          GoYeLanguage.fr: 'sans responsable',
          GoYeLanguage.pcm: 'no leader',
        },
        'levelsBelowCount': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} below',
          GoYeLanguage.yo: '{count} nísàlẹ̀',
          GoYeLanguage.ha: '{count} a ƙasa',
          GoYeLanguage.ig: '{count} n’okpuru',
          GoYeLanguage.fr: '{count} en dessous',
          GoYeLanguage.pcm: '{count} below',
        },
        'addLevel': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Add {level}',
          GoYeLanguage.yo: 'Fi {level} kún',
          GoYeLanguage.ha: 'Ƙara {level}',
          GoYeLanguage.ig: 'Tinye {level}',
          GoYeLanguage.fr: 'Ajouter {level}',
          GoYeLanguage.pcm: 'Add {level}',
        },
        'unitNameRequired': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Give the unit a name.',
          GoYeLanguage.yo: 'Fún ẹ̀ka náà ní orúkọ.',
          GoYeLanguage.ha: 'Ba rukunin suna.',
          GoYeLanguage.ig: 'Nye ngalaba a aha.',
          GoYeLanguage.fr: 'Donnez un nom à l’unité.',
          GoYeLanguage.pcm: 'Give the unit name.',
        },
        'parishHasNoBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'A parish has no level beneath it.',
          GoYeLanguage.yo: 'Parish kò ní ìpele ní ìsàlẹ̀ rẹ̀.',
          GoYeLanguage.ha: 'Parish ba ta da matakin da ke ƙasa.',
          GoYeLanguage.ig: 'Parish enweghị ọkwa dị n’okpuru ya.',
          GoYeLanguage.fr: 'Une paroisse n’a pas de niveau inférieur.',
          GoYeLanguage.pcm: 'Parish no get level under am.',
        },
        'onlyLevelBeneath': <GoYeLanguage, String>{
          GoYeLanguage.en: 'You can only create the level directly beneath your own unit.',
          GoYeLanguage.yo: 'Ìwọ lè dá ìpele tí ó wà ní ìsàlẹ̀ ẹ̀ka rẹ tààrà nìkan.',
          GoYeLanguage.ha: 'Za ka iya ƙirƙirar matakin da ke ƙarƙashin rukuninka kai tsaye kawai.',
          GoYeLanguage.ig: 'Ị nwere ike ịmepụta naanị ọkwa dị n’okpuru ngalaba gị ozugbo.',
          GoYeLanguage.fr:
              'Vous ne pouvez créer que le niveau directement sous votre unité.',
          GoYeLanguage.pcm: 'You fit only create the level wey dey under your own unit.',
        },
        'leaderAccountFailed': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Unit created, but the leader account failed: {error}. Create the account from the Users screen.',
          GoYeLanguage.yo:
              'A dá ẹ̀ka, ṣùgbọ́n àkọsílẹ̀ aṣáájú kùnà: {error}. Dá àkọsílẹ̀ náà '
              'láti ojú-ìwé Users.',
          GoYeLanguage.ha:
              'An ƙirƙiri rukuni, amma asusun shugaba ya kasa: {error}. Ƙirƙiri '
              'asusun daga shafin Users.',
          GoYeLanguage.ig:
              'Emepụtara ngalaba, mana akaụntụ onye ndu dara: {error}. Mepụta '
              'akaụntụ ahụ site na Users.',
          GoYeLanguage.fr:
              'Unité créée, mais le compte du responsable a échoué : {error}. '
              'Créez le compte depuis l’écran Users.',
          GoYeLanguage.pcm:
              'We create the unit, but the leader account fail: {error}. '
              'Create the account from Users screen.',
        },
        'nothingBeneathParish': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing can go beneath a parish',
          GoYeLanguage.yo: 'Kò sí nǹkan tí ó lè wà nísàlẹ̀ parish',
          GoYeLanguage.ha: 'Babu abin da zai iya kasancewa ƙarƙashin parish',
          GoYeLanguage.ig: 'Ọnweghị ihe ga-adị n’okpuru parish',
          GoYeLanguage.fr: 'Rien ne peut être sous une paroisse',
          GoYeLanguage.pcm: 'Nothing fit dey under parish',
        },
        'newLevel': <GoYeLanguage, String>{
          GoYeLanguage.en: 'New {level}',
          GoYeLanguage.yo: '{level} tuntun',
          GoYeLanguage.ha: 'Sabon {level}',
          GoYeLanguage.ig: '{level} ọhụrụ',
          GoYeLanguage.fr: 'Nouveau {level}',
          GoYeLanguage.pcm: 'New {level}',
        },
        'underUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Under {name}',
          GoYeLanguage.yo: 'Nísàlẹ̀ {name}',
          GoYeLanguage.ha: 'Ƙarƙashin {name}',
          GoYeLanguage.ig: 'N’okpuru {name}',
          GoYeLanguage.fr: 'Sous {name}',
          GoYeLanguage.pcm: 'Under {name}',
        },
        'leaderNameOptional': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Leader name (optional)',
          GoYeLanguage.yo: 'Orúkọ aṣáájú (kò pọn dandan)',
          GoYeLanguage.ha: 'Sunan shugaba (na zaɓi)',
          GoYeLanguage.ig: 'Aha onye ndu (ọ bụghị mmanye)',
          GoYeLanguage.fr: 'Nom du responsable (facultatif)',
          GoYeLanguage.pcm: 'Leader name (no be must)',
        },
        'createsAccountAndUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Creates their account and hands them this unit',
          GoYeLanguage.yo: 'Ń dá àkọsílẹ̀ wọn, ó sì fi ẹ̀ka yìí fún wọn',
          GoYeLanguage.ha: 'Zai ƙirƙiri asusunsu kuma ya ba su wannan rukuni',
          GoYeLanguage.ig: 'Na-emepụta akaụntụ ha ma nye ha ngalaba a',
          GoYeLanguage.fr: 'Crée son compte et lui confie cette unité',
          GoYeLanguage.pcm: 'E go create their account and give them this unit',
        },
        'leaderPhoneOptional': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Leader phone (optional)',
          GoYeLanguage.yo: 'Tẹlifóònù aṣáájú (kò pọn dandan)',
          GoYeLanguage.ha: 'Wayan shugaba (na zaɓi)',
          GoYeLanguage.ig: 'Ekwentị onye ndu (ọ bụghị mmanye)',
          GoYeLanguage.fr: 'Téléphone du responsable (facultatif)',
          GoYeLanguage.pcm: 'Leader phone (no be must)',
        },
        'signInWithCode': <GoYeLanguage, String>{
          GoYeLanguage.en: 'They sign in with a one-time code sent here',
          GoYeLanguage.yo: 'Wọ́n á wọlé pẹ̀lú kóòdù ẹ̀ẹ̀kan tí a fi ránṣẹ́ síbí',
          GoYeLanguage.ha: 'Za su shiga da lambar lokaci ɗaya da aka aika nan',
          GoYeLanguage.ig: 'Ha ga-abanye site na koodu otu oge ezigara ebe a',
          GoYeLanguage.fr: 'Il se connecte avec un code envoyé ici',
          GoYeLanguage.pcm: 'Dem go sign in with one-time code we send here',
        },
        'createUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Create unit',
          GoYeLanguage.yo: 'Dá ẹ̀ka',
          GoYeLanguage.ha: 'Ƙirƙiri rukuni',
          GoYeLanguage.ig: 'Mepụta ngalaba',
          GoYeLanguage.fr: 'Créer l’unité',
          GoYeLanguage.pcm: 'Create unit',
        },
        'createUnderMyUnit': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Create under my unit',
          GoYeLanguage.yo: 'Dá nísàlẹ̀ ẹ̀ka mi',
          GoYeLanguage.ha: 'Ƙirƙira ƙarƙashin rukunina',
          GoYeLanguage.ig: 'Mepụta n’okpuru ngalaba m',
          GoYeLanguage.fr: 'Créer sous mon unité',
          GoYeLanguage.pcm: 'Create under my unit',
        },
        'loadingHierarchy': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Loading your hierarchy…',
          GoYeLanguage.yo: 'Ń gbé ìtòlẹ́sẹẹsẹ rẹ wá…',
          GoYeLanguage.ha: 'Ana ɗauko tsarinka…',
          GoYeLanguage.ig: 'Na-ebu nhazi ọkwa gị…',
          GoYeLanguage.fr: 'Chargement de votre hiérarchie…',
          GoYeLanguage.pcm: 'Dey load your hierarchy…',
        },
        'couldNotLoadUnits': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load units.',
          GoYeLanguage.yo: 'Kò lè gbé àwọn ẹ̀ka wá.',
          GoYeLanguage.ha: 'An kasa ɗauko rukunoni.',
          GoYeLanguage.ig: 'Enweghị ike ibute ngalaba.',
          GoYeLanguage.fr: 'Impossible de charger les unités.',
          GoYeLanguage.pcm: 'We no fit load units.',
        },
        'noUnitsYet': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No units yet',
          GoYeLanguage.yo: 'Kò sí ẹ̀ka',
          GoYeLanguage.ha: 'Babu rukunoni tukuna',
          GoYeLanguage.ig: 'Enweghị ngalaba',
          GoYeLanguage.fr: 'Aucune unité pour l’instant',
          GoYeLanguage.pcm: 'No units yet',
        },
        'startWithCountry': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Start by creating a country.',
          GoYeLanguage.yo: 'Bẹ̀rẹ̀ pẹ̀lú dídá orílẹ̀-èdè kan.',
          GoYeLanguage.ha: 'Fara da ƙirƙirar ƙasa.',
          GoYeLanguage.ig: 'Malite site n’imepụta mba.',
          GoYeLanguage.fr: 'Commencez par créer un pays.',
          GoYeLanguage.pcm: 'Start by creating country.',
        },
        'unitNoLevelsBelow': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Your unit has no levels beneath it yet.',
          GoYeLanguage.yo: 'Ẹ̀ka rẹ kò tíì ní ìpele ní ìsàlẹ̀.',
          GoYeLanguage.ha: 'Rukuninka ba shi da matakai a ƙasa tukuna.',
          GoYeLanguage.ig: 'Ngalaba gị enwebeghị ọkwa dị n’okpuru.',
          GoYeLanguage.fr: 'Votre unité n’a pas encore de niveaux inférieurs.',
          GoYeLanguage.pcm: 'Your unit never get level under am yet.',
        },
        'createCountry': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Create a country',
          GoYeLanguage.yo: 'Dá orílẹ̀-èdè',
          GoYeLanguage.ha: 'Ƙirƙiri ƙasa',
          GoYeLanguage.ig: 'Mepụta mba',
          GoYeLanguage.fr: 'Créer un pays',
          GoYeLanguage.pcm: 'Create country',
        },

        // ------------------------------------------------------------ messages
        'messageUsage': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Message usage',
          GoYeLanguage.yo: 'Ìlò àwọn ìfiránṣẹ́',
          GoYeLanguage.ha: 'Amfanin saƙonni',
          GoYeLanguage.ig: 'Ojiji ozi',
          GoYeLanguage.fr: 'Utilisation des messages',
          GoYeLanguage.pcm: 'Message usage',
        },
        'messagesSentOf': <GoYeLanguage, String>{
          GoYeLanguage.en: '{used} of {cap} messages sent',
          GoYeLanguage.yo: '{used} nínú {cap} ìfiránṣẹ́ tí a rán',
          GoYeLanguage.ha: 'An aika {used} daga {cap} saƙonni',
          GoYeLanguage.ig: 'Ezigara {used} n’ime {cap} ozi',
          GoYeLanguage.fr: '{used} messages sur {cap} envoyés',
          GoYeLanguage.pcm: '{used} out of {cap} messages we send',
        },
        'messagesRefused': <GoYeLanguage, String>{
          GoYeLanguage.en:
              '{count} message(s) refused by a cap or a vendor — those are demand, not spend.',
          GoYeLanguage.yo:
              'A kọ̀ ìfiránṣẹ́ {count} nítorí ìpín tàbí vendor — ìyẹn ni ìbéèrè, '
              'kì í ṣe ìnáwó.',
          GoYeLanguage.ha:
              'An ƙi saƙo {count} saboda iyaka ko vendor — waɗannan buƙatu ne, ba '
              'kashe kuɗi ba.',
          GoYeLanguage.ig:
              'Ajụrụ ozi {count} n’ihi oke ma ọ bụ vendor — ndị a bụ arịrịọ, ọ '
              'bụghị mmefu.',
          GoYeLanguage.fr:
              '{count} message(s) refusé(s) par un plafond ou un fournisseur — '
              'c’est de la demande, pas une dépense.',
          GoYeLanguage.pcm:
              'We refuse {count} message(s) because of cap or vendor — na demand '
              'be that, no be money we spend.',
        },
        'readingUsage': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Reading this month’s usage…',
          GoYeLanguage.yo: 'Ń ka ìlò oṣù yìí…',
          GoYeLanguage.ha: 'Ana karanta amfanin wannan watan…',
          GoYeLanguage.ig: 'Na-agụ ojiji ọnwa a…',
          GoYeLanguage.fr: 'Lecture de l’utilisation du mois…',
          GoYeLanguage.pcm: 'Dey read this month usage…',
        },
        'sentCount': <GoYeLanguage, String>{
          GoYeLanguage.en: '{count} sent',
          GoYeLanguage.yo: 'A rán {count}',
          GoYeLanguage.ha: 'An aika {count}',
          GoYeLanguage.ig: 'Ezigara {count}',
          GoYeLanguage.fr: '{count} envoyé(s)',
          GoYeLanguage.pcm: 'We send {count}',
        },
        'sentRefused': <GoYeLanguage, String>{
          GoYeLanguage.en: '{sent} sent · {refused} refused',
          GoYeLanguage.yo: '{sent} rán · {refused} kọ̀',
          GoYeLanguage.ha: '{sent} an aika · {refused} an ƙi',
          GoYeLanguage.ig: '{sent} ezigara · {refused} ajụrụ',
          GoYeLanguage.fr: '{sent} envoyé(s) · {refused} refusé(s)',
          GoYeLanguage.pcm: '{sent} send · {refused} refuse',
        },
        'disabledCapZeroShort': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Disabled (cap is 0).',
          GoYeLanguage.yo: 'Ti dákẹ́ (ìpín jẹ́ 0).',
          GoYeLanguage.ha: 'An kashe (iyaka 0).',
          GoYeLanguage.ig: 'E gbanyụrụ (oke bụ 0).',
          GoYeLanguage.fr: 'Désactivé (plafond 0).',
          GoYeLanguage.pcm: 'We disable am (cap na 0).',
        },
        'capResetsNextMonth': <GoYeLanguage, String>{
          GoYeLanguage.en: 'No messages will be sent until the cap resets next month.',
          GoYeLanguage.yo: 'Kò sí ìfiránṣẹ́ tí yóò lọ kí ìpín tó tún padà lóṣù tó ń bọ̀.',
          GoYeLanguage.ha: 'Ba za a aika saƙo ba sai iyakar ta sake a watan mai zuwa.',
          GoYeLanguage.ig: 'A gaghị eziga ozi ruo mgbe oke ga-amalite ọzọ ọnwa na-abịa.',
          GoYeLanguage.fr:
              'Aucun message ne sera envoyé avant la réinitialisation le mois prochain.',
          GoYeLanguage.pcm: 'No message go send until cap reset next month.',
        },
        'month': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Month {month}',
          GoYeLanguage.yo: 'Oṣù {month}',
          GoYeLanguage.ha: 'Watan {month}',
          GoYeLanguage.ig: 'Ọnwa {month}',
          GoYeLanguage.fr: 'Mois {month}',
          GoYeLanguage.pcm: 'Month {month}',
        },
        'nothingRefused': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing was refused this month.',
          GoYeLanguage.yo: 'Kò sí nǹkan tí a kọ̀ lóṣù yìí.',
          GoYeLanguage.ha: 'Ba a ƙi kome ba a wannan watan.',
          GoYeLanguage.ig: 'Ọnweghị ihe a jụrụ ọnwa a.',
          GoYeLanguage.fr: 'Rien n’a été refusé ce mois-ci.',
          GoYeLanguage.pcm: 'Nothing dey refused this month.',
        },
        'notConfigured': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Not configured: {channels}',
          GoYeLanguage.yo: 'Kò tíì ṣètò: {channels}',
          GoYeLanguage.ha: 'Ba a daidaita ba: {channels}',
          GoYeLanguage.ig: 'Edobeghị: {channels}',
          GoYeLanguage.fr: 'Non configuré : {channels}',
          GoYeLanguage.pcm: 'We never set am: {channels}',
        },
        'channelsOnMock': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Those channels are running on the dev mock and will not reach anyone.',
          GoYeLanguage.yo:
              'Àwọn ìkànnì wọ̀nyí ń lo mock dev, wọn kò ní dé ọ̀dọ̀ ẹnikẹ́ni.',
          GoYeLanguage.ha:
              'Waɗannan tashoshi suna aiki da mock na dev, ba za su isa ga kowa ba.',
          GoYeLanguage.ig:
              'Ọwa ndị a na-eji mock dev, ha agaghị eru onye ọ bụla aka.',
          GoYeLanguage.fr:
              'Ces canaux utilisent le mock de dev et n’atteindront personne.',
          GoYeLanguage.pcm:
              'Those channels dey use dev mock, so dem no go reach anybody.',
        },
        'byMessageKind': <GoYeLanguage, String>{
          GoYeLanguage.en: 'By message kind',
          GoYeLanguage.yo: 'Nípa irú ìfiránṣẹ́',
          GoYeLanguage.ha: 'Ta nau’in saƙo',
          GoYeLanguage.ig: 'Site n’ụdị ozi',
          GoYeLanguage.fr: 'Par type de message',
          GoYeLanguage.pcm: 'By message kind',
        },
        'disabledCapZero': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Disabled (cap is 0). No messages will be sent until the cap resets next month.',
          GoYeLanguage.yo:
              'Ti dákẹ́ (ìpín jẹ́ 0). Kò sí ìfiránṣẹ́ tí yóò lọ kí ìpín tó '
              'tún padà lóṣù tó ń bọ̀.',
          GoYeLanguage.ha:
              'An kashe (iyaka 0). Ba za a aika saƙo ba sai iyakar ta sake '
              'watan mai zuwa.',
          GoYeLanguage.ig:
              'E gbanyụrụ (oke bụ 0). A gaghị eziga ozi ruo mgbe oke ga-amalite '
              'ọzọ ọnwa na-abịa.',
          GoYeLanguage.fr:
              'Désactivé (plafond 0). Aucun message ne sera envoyé avant la '
              'réinitialisation le mois prochain.',
          GoYeLanguage.pcm:
              'We disable am (cap na 0). No message go send until cap reset next month.',
        },

        // ------------------------------------------------------------ privacy
        'privacyFor': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Privacy — {name}',
          GoYeLanguage.yo: 'Àṣírí — {name}',
          GoYeLanguage.ha: 'Sirri — {name}',
          GoYeLanguage.ig: 'Nzuzo — {name}',
          GoYeLanguage.fr: 'Confidentialité — {name}',
          GoYeLanguage.pcm: 'Privacy — {name}',
        },
        'privacySubtitle': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'What the church holds, what was agreed, and what can be removed.',
          GoYeLanguage.yo:
              'Ohun tí ṣọ́ọ̀ṣì ní, ohun tí a gbà, àti ohun tí a lè yọ kúrò.',
          GoYeLanguage.ha:
              'Abin da coci ke da shi, abin da aka amince, da abin da za a iya '
              'cirewa.',
          GoYeLanguage.ig:
              'Ihe ụka nwere, ihe e kwenyere, na ihe a ga-ewepụ.',
          GoYeLanguage.fr:
              'Ce que l’église détient, ce qui a été accepté et ce qui peut être supprimé.',
          GoYeLanguage.pcm:
              'Wetin church get, wetin person agree, and wetin we fit remove.',
        },
        'everythingHeldAbout': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Everything held about {name}',
          GoYeLanguage.yo: 'Gbogbo ohun tí a ní nípa {name}',
          GoYeLanguage.ha: 'Duk abin da ake da shi game da {name}',
          GoYeLanguage.ig: 'Ihe niile e nwere gbasara {name}',
          GoYeLanguage.fr: 'Tout ce qui est détenu sur {name}',
          GoYeLanguage.pcm: 'Everything we get about {name}',
        },
        'exportReady': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Export ready.',
          GoYeLanguage.yo: 'Ìgbéjáde ṣetán.',
          GoYeLanguage.ha: 'An shirya fitarwa.',
          GoYeLanguage.ig: 'Nbudata dị njikere.',
          GoYeLanguage.fr: 'Export prêt.',
          GoYeLanguage.pcm: 'Export ready.',
        },
        'exportMyData': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Export my data',
          GoYeLanguage.yo: 'Gbé dátà mi jáde',
          GoYeLanguage.ha: 'Fitar da bayanana',
          GoYeLanguage.ig: 'Bupụta data m',
          GoYeLanguage.fr: 'Exporter mes données',
          GoYeLanguage.pcm: 'Export my data',
        },
        'withdrawConsent': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Withdraw consent',
          GoYeLanguage.yo: 'Yọ ìgbàwọlé kúrò',
          GoYeLanguage.ha: 'Janye izini',
          GoYeLanguage.ig: 'Wepụ nkwenye',
          GoYeLanguage.fr: 'Retirer le consentement',
          GoYeLanguage.pcm: 'Withdraw consent',
        },
        'withdrawConsentExplanation': <GoYeLanguage, String>{
          GoYeLanguage.en:
              '{name} will stop being contacted. Pending reminders are cancelled and the record stops appearing in follow-up lists. The record itself stays (7 years, then anonymised).',
          GoYeLanguage.yo:
              'A kò ní kàn sí {name} mọ́. A ó fagilé àwọn ìránnilétí tó kù, '
              'àkọsílẹ̀ náà kò sì ní farahàn nínú àtòjọ ìtọ́jú mọ́. Àkọsílẹ̀ '
              'fúnra rẹ̀ yóò wà (ọdún 7, lẹ́yìn náà a ó pa orúkọ rẹ́).',
          GoYeLanguage.ha:
              'Za a daina tuntuɓar {name}. Za a soke tunatarwa da suka rage, '
              'rikodin ba zai ƙara bayyana a jerin bibiya ba. Rikodin kansa zai '
              'kasance (shekaru 7, sannan a ɓoye shi).',
          GoYeLanguage.ig:
              'A gaghị akpọtụrụ {name} ọzọ. A ga-akagbu ihe ncheta fọdụrụ, '
              'ndekọ ahụ agaghị apụta na ndepụta nlekọta ọzọ. Ndekọ ahụ n’onwe ya '
              'ga-adịgide (afọ 7, emesịa zoo ya).',
          GoYeLanguage.fr:
              '{name} ne sera plus contacté(e). Les rappels en attente sont '
              'annulés et la fiche disparaît des listes de suivi. La fiche '
              'elle-même est conservée (7 ans, puis anonymisée).',
          GoYeLanguage.pcm:
              'We go stop contacting {name}. We go cancel the reminders wey remain '
              'and the record no go show for follow-up list again. The record '
              'itself go stay (7 years, then we hide am).',
        },
        'eraseExplanation': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Every identifying detail about {name} (name, phone, address, notes, gender, age) will be cleared now. This cannot be undone. The record survives without those details so the church’s totals stay correct, and an audit note records what was cleared.',
          GoYeLanguage.yo:
              'Gbogbo àlàyé tí ó dá {name} mọ̀ (orúkọ, tẹlifóònù, adrẹ́sì, '
              'àkọsílẹ̀, àkọ́bí, ọjọ́ orí) ni a ó pa rẹ́ báyìí. A kò lè dá a padà. '
              'Àkọsílẹ̀ yóò wà láìsí àwọn àlàyé wọ̀nyí kí ìṣirò ṣọ́ọ̀ṣì lè tọ́, '
              'a ó sì kọ àkọsílẹ̀ ìṣàyẹ̀wò ohun tí a pa rẹ́.',
          GoYeLanguage.ha:
              'Duk bayanan da ke nuna {name} (suna, waya, adireshi, bayanai, '
              'jinsi, shekaru) za a share yanzu. Ba za a iya dawo da su ba. '
              'Rikodin zai kasance ba tare da waɗannan ba domin jimillar coci ta '
              'kasance daidai, kuma za a rubuta abin da aka share.',
          GoYeLanguage.ig:
              'A ga-ehichapụ nkọwa ọ bụla na-egosi {name} (aha, ekwentị, adreesị, '
              'ndetu, okike, afọ) ugbu a. Enweghị ike iweghachi ya. Ndekọ ahụ '
              'ga-adịgide na-enweghị nkọwa ndị a ka mkpokọta ụka wee zie ezi, a '
              'ga-edekwa ihe ehichapụrụ.',
          GoYeLanguage.fr:
              'Toutes les données identifiantes de {name} (nom, téléphone, adresse, '
              'notes, sexe, âge) seront effacées maintenant. Cette action est '
              'irréversible. La fiche subsiste sans ces données pour que les '
              'totaux de l’église restent exacts, et une note d’audit consigne '
              'ce qui a été effacé.',
          GoYeLanguage.pcm:
              'We go clear every detail wey show who {name} be (name, phone, '
              'address, notes, gender, age) now. We no fit bring am back. The '
              'record go stay without those details so church total go correct, '
              'and we go write down wetin we clear.',
        },
        'withdrawConsentQuestion': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Withdraw consent?',
          GoYeLanguage.yo: 'Yọ ìgbàwọlé kúrò?',
          GoYeLanguage.ha: 'Janye izini?',
          GoYeLanguage.ig: 'Wepụ nkwenye?',
          GoYeLanguage.fr: 'Retirer le consentement ?',
          GoYeLanguage.pcm: 'Withdraw consent?',
        },
        'consentWithdrawn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Consent withdrawn. Contact has stopped.',
          GoYeLanguage.yo: 'A ti yọ ìgbàwọlé kúrò. Ìkànni ti dúró.',
          GoYeLanguage.ha: 'An janye izini. An daina tuntuɓa.',
          GoYeLanguage.ig: 'Ewepụrụ nkwenye. Akwụsịla ịkpọtụrụ.',
          GoYeLanguage.fr: 'Consentement retiré. Le contact a cessé.',
          GoYeLanguage.pcm: 'We withdraw the consent. We stop contacting am.',
        },
        'removeMyData': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Remove my data',
          GoYeLanguage.yo: 'Yọ dátà mi kúrò',
          GoYeLanguage.ha: 'Cire bayanana',
          GoYeLanguage.ig: 'Wepụ data m',
          GoYeLanguage.fr: 'Supprimer mes données',
          GoYeLanguage.pcm: 'Remove my data',
        },
        'removeMyDataQuestion': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Remove my data?',
          GoYeLanguage.yo: 'Yọ dátà mi kúrò?',
          GoYeLanguage.ha: 'Cire bayanana?',
          GoYeLanguage.ig: 'Wepụ data m?',
          GoYeLanguage.fr: 'Supprimer mes données ?',
          GoYeLanguage.pcm: 'Remove my data?',
        },
        'removeDataExplanation': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Every identifying detail about {name} (name, phone, address and more) is cleared and cannot be restored. The record stays in the church’s counts, but nobody can see who it was.',
          GoYeLanguage.yo:
              'Gbogbo àlàyé tí ó dá {name} mọ̀ (orúkọ, tẹlifóònù, adrẹ́sì àti '
              'bẹ́ẹ̀ bẹ́ẹ̀ lọ) ni a ó pa rẹ́, a kò sì lè dá a padà. Àkọsílẹ̀ yóò '
              'wà nínú ìṣirò ṣọ́ọ̀ṣì, ṣùgbọ́n ẹnikẹ́ni kò lè mọ ẹni tí ó jẹ́.',
          GoYeLanguage.ha:
              'Duk bayanan da ke nuna {name} (suna, waya, adireshi da sauransu) '
              'za a share kuma ba za a iya dawo da su ba. Rijistar za ta kasance '
              'a lissafin coci, amma babu wanda zai ga ko wanene.',
          GoYeLanguage.ig:
              'A ga-ehichapụ nkọwa ọ bụla na-egosi {name} (aha, ekwentị, adreesị '
              'na ndị ọzọ) na-enweghị ike iweghachi ha. Ndekọ ga-anọgide na '
              'ọnụọgụ ụka, mana onye ọ bụla agaghị ahụ onye ọ bụ.',
          GoYeLanguage.fr:
              'Toutes les données identifiantes de {name} (nom, téléphone, adresse…) '
              'sont effacées sans possibilité de restauration. L’enregistrement '
              'reste dans les statistiques, mais personne ne peut voir qui c’était.',
          GoYeLanguage.pcm:
              'We go clear every detail wey show who {name} be (name, phone, '
              'address and more) and we no fit bring am back. The record go still '
              'dey inside church counts, but nobody go see who e be.',
        },
        'removeTheData': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Remove the data',
          GoYeLanguage.yo: 'Yọ dátà náà kúrò',
          GoYeLanguage.ha: 'Cire bayanan',
          GoYeLanguage.ig: 'Wepụ data ahụ',
          GoYeLanguage.fr: 'Supprimer les données',
          GoYeLanguage.pcm: 'Remove the data',
        },
        'dataRemoved': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Data removed. {count} field(s) cleared.',
          GoYeLanguage.yo: 'A yọ dátà kúrò. A pa ààyè {count} rẹ́.',
          GoYeLanguage.ha: 'An cire bayanai. An share fili {count}.',
          GoYeLanguage.ig: 'Ewepụrụ data. Ehichapụrụ ubi {count}.',
          GoYeLanguage.fr: 'Données supprimées. {count} champ(s) effacé(s).',
          GoYeLanguage.pcm: 'We remove the data. We clear {count} field(s).',
        },
        'textVersion': <GoYeLanguage, String>{
          GoYeLanguage.en: 'text {version}',
          GoYeLanguage.yo: 'ọ̀rọ̀ {version}',
          GoYeLanguage.ha: 'rubutu {version}',
          GoYeLanguage.ig: 'ederede {version}',
          GoYeLanguage.fr: 'texte {version}',
          GoYeLanguage.pcm: 'text {version}',
        },
        'consentGiven': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Consent given',
          GoYeLanguage.yo: 'Ìgbàwọlé ti wáyé',
          GoYeLanguage.ha: 'An ba izini',
          GoYeLanguage.ig: 'E nyere nkwenye',
          GoYeLanguage.fr: 'Consentement donné',
          GoYeLanguage.pcm: 'Person agree',
        },
        'consentWithdrawnEntry': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Consent withdrawn',
          GoYeLanguage.yo: 'A yọ ìgbàwọlé kúrò',
          GoYeLanguage.ha: 'An janye izini',
          GoYeLanguage.ig: 'Ewepụrụ nkwenye',
          GoYeLanguage.fr: 'Consentement retiré',
          GoYeLanguage.pcm: 'Person withdraw consent',
        },
        'recordedOn': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Recorded {date}',
          GoYeLanguage.yo: 'A kọ sílẹ̀ {date}',
          GoYeLanguage.ha: 'An rubuta {date}',
          GoYeLanguage.ig: 'Edekọrọ {date}',
          GoYeLanguage.fr: 'Enregistré le {date}',
          GoYeLanguage.pcm: 'We record am {date}',
        },
        'consentHistory': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Consent history',
          GoYeLanguage.yo: 'Ìtàn ìgbàwọlé',
          GoYeLanguage.ha: 'Tarihin izini',
          GoYeLanguage.ig: 'Akụkọ nkwenye',
          GoYeLanguage.fr: 'Historique du consentement',
          GoYeLanguage.pcm: 'Consent history',
        },
        'wordingAgreedTo': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The wording they agreed to',
          GoYeLanguage.yo: 'Ọ̀rọ̀ tí wọ́n gbà',
          GoYeLanguage.ha: 'Kalmomin da suka amince da su',
          GoYeLanguage.ig: 'Okwu ha kwenyere',
          GoYeLanguage.fr: 'Le texte accepté',
          GoYeLanguage.pcm: 'The wording wey person agree to',
        },
        'loadingConsentText': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Loading the current consent text…',
          GoYeLanguage.yo: 'Ń gbé ọ̀rọ̀ ìgbàwọlé wá…',
          GoYeLanguage.ha: 'Ana ɗauko rubutun izini…',
          GoYeLanguage.ig: 'Na-ebu ederede nkwenye…',
          GoYeLanguage.fr: 'Chargement du texte de consentement…',
          GoYeLanguage.pcm: 'Dey load the consent text…',
        },
        'consentHistoryUnavailable': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Consent history unavailable: {error}',
          GoYeLanguage.yo: 'Ìtàn ìgbàwọlé kò sí: {error}',
          GoYeLanguage.ha: 'Tarihin izini ba ya samuwa: {error}',
          GoYeLanguage.ig: 'Akụkọ nkwenye adịghị: {error}',
          GoYeLanguage.fr: 'Historique du consentement indisponible : {error}',
          GoYeLanguage.pcm: 'Consent history no dey: {error}',
        },
        'privacyTooltip': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Privacy: export, withdraw consent or remove my data',
          GoYeLanguage.yo: 'Àṣírí: gbé jáde, yọ ìgbàwọlé kúrò tàbí yọ dátà mi',
          GoYeLanguage.ha: 'Sirri: fitarwa, janye izini ko cire bayanana',
          GoYeLanguage.ig: 'Nzuzo: bupụta, wepụ nkwenye ma ọ bụ wepụ data m',
          GoYeLanguage.fr:
              'Confidentialité : exporter, retirer le consentement ou supprimer mes données',
          GoYeLanguage.pcm:
              'Privacy: export, withdraw consent or remove my data',
        },

        // ------------------------------------------------------------ login
        'enterEmailPassword': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Enter your email and password.',
          GoYeLanguage.yo: 'Tẹ ímeèlì àti ọ̀rọ̀ ìkọ̀kọ̀ rẹ.',
          GoYeLanguage.ha: 'Shigar da imel da kalmar sirrinka.',
          GoYeLanguage.ig: 'Tinye email na okwuntụghe gị.',
          GoYeLanguage.fr: 'Saisissez votre e-mail et votre mot de passe.',
          GoYeLanguage.pcm: 'Put your email and password.',
        },
        'codeIsSixDigits': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The code is six digits.',
          GoYeLanguage.yo: 'Kóòdù náà jẹ́ ẹ̀mẹ́fà.',
          GoYeLanguage.ha: 'Lambar tana da lambobi shida.',
          GoYeLanguage.ig: 'Koodu ahụ bụ ọnụọgụ isii.',
          GoYeLanguage.fr: 'Le code comporte six chiffres.',
          GoYeLanguage.pcm: 'The code na six digits.',
        },
        'enterPhone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Enter your phone number.',
          GoYeLanguage.yo: 'Tẹ nọ́mbà tẹlifóònù rẹ.',
          GoYeLanguage.ha: 'Shigar da lambar wayarka.',
          GoYeLanguage.ig: 'Tinye nọmba ekwentị gị.',
          GoYeLanguage.fr: 'Saisissez votre numéro de téléphone.',
          GoYeLanguage.pcm: 'Put your phone number.',
        },

        // ------------------------------------------------- Phase 7: training
        'helpAndSupport': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Help & Support',
          GoYeLanguage.yo: 'Ìrànwọ́ àti Àtìlẹ́yìn',
          GoYeLanguage.ha: 'Taimako da Goyon Baya',
          GoYeLanguage.ig: 'Enyemaka na Nkwado',
          GoYeLanguage.fr: 'Aide et assistance',
          GoYeLanguage.pcm: 'Help and Support',
        },
        'helpIntro': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Most problems are answered below. If yours is not, message the '
              'helpdesk on WhatsApp — a person reads it during working hours.',
          GoYeLanguage.yo:
              'Ọ̀pọ̀ ìṣòro ni a ti dáhùn nísàlẹ̀. Bí tìrẹ kò bá sí, fi ẹ̀rọ '
              'ìránnilétí ránṣẹ́ sí WhatsApp — ènìyàn ń kà á ní àkókò iṣẹ́.',
          GoYeLanguage.ha:
              'Yawancin matsaloli an amsa su a ƙasa. Idan naka ba ya nan, aika '
              'saƙo zuwa WhatsApp — mutum yana karanta shi a lokacin aiki.',
          GoYeLanguage.ig:
              'A zara ọtụtụ nsogbu n\'okpuru. Ọ bụrụ na nke gị adịghị, zipu '
              'ozi na WhatsApp — mmadụ na-agụ ya n\'oge ọrụ.',
          GoYeLanguage.fr:
              'La plupart des problèmes sont traités ci-dessous. Sinon, '
              'écrivez au support sur WhatsApp : une personne le lit pendant '
              'les heures de travail.',
          GoYeLanguage.pcm:
              'Most problem dey answered under here. If your own no dey, send '
              'message on WhatsApp — person dey read am for work hours.',
        },
        'helpWhatsAppButton': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Message the helpdesk on WhatsApp',
          GoYeLanguage.yo: 'Fi ẹ̀rọ ìránnilétí ránṣẹ́ sí WhatsApp',
          GoYeLanguage.ha: 'Aika saƙo ga masu taimako a WhatsApp',
          GoYeLanguage.ig: 'Zipu ozi na WhatsApp',
          GoYeLanguage.fr: 'Écrire au support sur WhatsApp',
          GoYeLanguage.pcm: 'Message the helpdesk on WhatsApp',
        },
        'helpWhatsAppWhy': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Answers Monday to Friday, 9am to 5pm. Outside those hours you '
              'will get a reply the next working day.',
          GoYeLanguage.yo:
              'Ìdáhùn lọ́jọ́ Ajé sí Ẹtì, 9am sí 5pm. Ní àkókò mìíràn, ìdáhùn '
              'yóò dé lọ́jọ́ iṣẹ́ tó kàn.',
          GoYeLanguage.ha:
              'Amsa Litinin zuwa Juma\'a, 9am zuwa 5pm. Wajen haka, za ka samu '
              'amsa ranar aiki ta gaba.',
          GoYeLanguage.ig:
              'A na-aza Mọnde ruo Fraịde, 9am ruo 5pm. N\'èzighị otú ahụ, ị '
              'ga-enweta azịza n\'ụbọchị ọrụ na-esote.',
          GoYeLanguage.fr:
              'Réponse du lundi au vendredi, de 9h à 17h. En dehors de ces '
              'heures, vous aurez une réponse le jour ouvré suivant.',
          GoYeLanguage.pcm:
              'Answer Monday to Friday, 9am to 5pm. Outside that time, reply '
              'go come next working day.',
        },
        'helpNoHelpdesk': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'This build has no helpdesk number. Ask your parish office who '
              'to contact.',
          GoYeLanguage.yo:
              'Ẹ̀dá yìí kò ní nọ́mbà ìrànwọ́. Béèrè lọ́wọ́ ọ́fíìsì ìjọ rẹ.',
          GoYeLanguage.ha:
              'Wannan sigar ba ta da lambar taimako. Tambayi ofishin Ikilisiya.',
          GoYeLanguage.ig:
              'Mbipụta a enweghị nọmba enyemaka. Jụọ ụlọ ọrụ ụka gị.',
          GoYeLanguage.fr:
              'Cette version n\'a pas de numéro de support. Demandez au bureau '
              'de votre paroisse.',
          GoYeLanguage.pcm:
              'This build no get helpdesk number. Ask your parish office who '
              'you go call.',
        },
        'helpCallButton': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Call {number}',
          GoYeLanguage.yo: 'Pe {number}',
          GoYeLanguage.ha: 'Kira {number}',
          GoYeLanguage.ig: 'Kpọọ {number}',
          GoYeLanguage.fr: 'Appeler le {number}',
          GoYeLanguage.pcm: 'Call {number}',
        },
        'helpCopiedNumber': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not open the app. The number was copied:',
          GoYeLanguage.yo: 'Kò lè ṣí app náà. A ti dà nọ́mbà náà:',
          GoYeLanguage.ha: 'An kasa buɗe manhajar. An kwafi lambar:',
          GoYeLanguage.ig: 'Enweghị ike imepe ngwa. E depụtaghachiri nọmba:',
          GoYeLanguage.fr:
              'Impossible d\'ouvrir l\'application. Le numéro a été copié :',
          GoYeLanguage.pcm: 'App no open. Dem copy the number:',
        },
        'helpCommonProblems': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Common problems',
          GoYeLanguage.yo: 'Àwọn ìṣòro tí ó wọ́pọ̀',
          GoYeLanguage.ha: 'Matsalolin da suka zama ruwan dare',
          GoYeLanguage.ig: 'Nsogbu ndị a na-ahụkarị',
          GoYeLanguage.fr: 'Problèmes courants',
          GoYeLanguage.pcm: 'Common problems',
        },
        'helpRetakeTour': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Show me the tour again',
          GoYeLanguage.yo: 'Fi ìrìnàjò náà hàn mí lẹ́ẹ̀kan sí i',
          GoYeLanguage.ha: 'Nuna mini ziyarar koyarwar kuma',
          GoYeLanguage.ig: 'Gosi m njegharị mmụta ahụ ọzọ',
          GoYeLanguage.fr: 'Revoir la visite guidée',
          GoYeLanguage.pcm: 'Show me the tour again',
        },
        'helpCannotSignInTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'I cannot sign in',
          GoYeLanguage.yo: 'N kò lè wọlé',
          GoYeLanguage.ha: 'Ba na iya shiga',
          GoYeLanguage.ig: 'Enweghị m ike ịbanye',
          GoYeLanguage.fr: 'Je ne peux pas me connecter',
          GoYeLanguage.pcm: 'I no fit sign in',
        },
        'helpCannotSignInBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Check the number is the one your parish office registered, with '
              'the +234 or 0 at the front. If the code never arrives, wait a '
              'minute and tap Send code again — asking five times in a row '
              'makes the system slow you down. Still nothing? Your parish '
              'office can see whether your number is registered.',
          GoYeLanguage.yo:
              'Ṣàyẹ̀wò pé nọ́mbà náà ni ọ́fíìsì ìjọ rẹ forúkọ sílẹ̀, pẹ̀lú +234 '
              'tàbí 0 ní ìbẹ̀rẹ̀. Tí kóòdù kò bá dé, dúró ìṣẹ́jú kan kí o sì '
              'tẹ Send code. Béèrè lẹ́ẹ̀kan púpọ̀ á mú kí ètò náà lọ jẹ́jẹ́.',
          GoYeLanguage.ha:
              'Tabbatar lambar ita ce da ofishin Ikilisiya ya yi rajista, da '
              '+234 ko 0 a farko. Idan lambar ba ta zuwa, jira minti ɗaya ka '
              'sake danna Send code. Neman sau da yawa yana jinkirta ka.',
          GoYeLanguage.ig:
              'Lelee na nọmba ahụ bụ nke ụlọ ọrụ ụka gị debanyere aha, ya na '
              '+234 ma ọ bụ 0 na mbido. Ọ bụrụ na koodu abịaghị, chere otu '
              'nkeji ma pịa Send code ọzọ.',
          GoYeLanguage.fr:
              'Vérifiez que le numéro est celui enregistré par votre paroisse, '
              'avec +234 ou 0 devant. Si le code n\'arrive pas, attendez une '
              'minute et appuyez de nouveau sur Envoyer le code.',
          GoYeLanguage.pcm:
              'Check say na the number your parish office register, with +234 '
              'or 0 for front. If code no come, wait one minute then tap Send '
              'code again. Ask plenty times go make system slow you down.',
        },
        'helpNoNetworkTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'My phone has no network',
          GoYeLanguage.yo: 'Fọ́nù mi kò ní nẹ́tíwọ́kì',
          GoYeLanguage.ha: 'Wayata ba ta da cibiyar sadarwa',
          GoYeLanguage.ig: 'Ekwentị m enweghị netwọkụ',
          GoYeLanguage.fr: 'Mon téléphone n\'a pas de réseau',
          GoYeLanguage.pcm: 'My phone no get network',
        },
        'helpNoNetworkBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Keep working. A convert you add is saved on the phone and sent '
              'by itself when the network comes back — you do not have to add '
              'it again. The badge at the top tells you how many are waiting.',
          GoYeLanguage.yo:
              'Tẹ̀síwájú ṣiṣẹ́. Ẹni tí o yí padà ni a fi pamọ́ sínú fọ́nù, yóò '
              'sì ránṣẹ́ fúnra rẹ̀ nígbà tí nẹ́tíwọ́kì bá padà. Àmì ní '
              'òkè náà sọ iye tí ń dúró.',
          GoYeLanguage.ha:
              'Ci gaba da aiki. Wanda ka ƙara ana ajiye shi a waya kuma zai '
              'aika da kansa idan cibiyar sadarwa ta dawo. Alamar a sama tana '
              'nuna nawa ne ke jira.',
          GoYeLanguage.ig:
              'Nọgidenụ na-arụ ọrụ. Onye ọhụrụ ị gbakwụnyere na-echekwa na '
              'ekwentị ma ga-eziga onwe ya mgbe netwọkụ lọtara.',
          GoYeLanguage.fr:
              'Continuez à travailler. Un converti ajouté est enregistré sur le '
              'téléphone et envoyé tout seul au retour du réseau. Le badge en '
              'haut indique combien attendent.',
          GoYeLanguage.pcm:
              'Keep working. Convert you add dey save for phone, e go send '
              'itself when network come back. The badge on top tell you how '
              'many dey wait.',
        },
        'helpDuplicateTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'I added the same convert twice',
          GoYeLanguage.yo: 'Mo ṣàfikún ẹni kan lẹ́ẹ̀mejì',
          GoYeLanguage.ha: 'Na ƙara mutum ɗaya sau biyu',
          GoYeLanguage.ig: 'Agbakwunyere otu onye ugboro abụọ',
          GoYeLanguage.fr: 'J\'ai ajouté le même converti deux fois',
          GoYeLanguage.pcm: 'I add the same convert two times',
        },
        'helpDuplicateBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'A warning about a duplicate phone number does not stop you '
              'saving — sometimes a family really does share one number. If you '
              'made a second record by mistake, open it and delete it: only the '
              'person who entered it, or their parish pastor, can.',
          GoYeLanguage.yo:
              'Ìkìlọ̀ nípa nọ́mbà tí ó ti wà kò dá ẹ́ dúró. Bí o bá ṣe àṣìṣe '
              'ṣàfikún, ṣí i kí o sì pa á rẹ́: ẹni tó kọ ọ́ tàbí pásítọ̀ '
              'ìjọ rẹ̀ nìkan lè ṣe bẹ́ẹ̀.',
          GoYeLanguage.ha:
              'Gargadin lambar da ta riga ta wanzu ba ya hana ka adanawa. Idan '
              'ka yi kuskure ka ƙara na biyu, buɗe shi ka goge: wanda ya rubuta '
              'shi ko fasto ne kawai zai iya.',
          GoYeLanguage.ig:
              'Ịdọ aka ná ntị banyere nọmba ekwentị enwere adịghị egbochi gị '
              'ichekwa. Ọ bụrụ na i mehiere tinye nke abụọ, mepee ya ma hichapụ: '
              'naanị onye dere ya ma ọ bụ pastọ parish gị nwere ike.',
          GoYeLanguage.fr:
              'Un avertissement de doublon ne vous empêche pas d\'enregistrer : '
              'une famille partage parfois un seul numéro. En cas d\'erreur, '
              'ouvrez la fiche et supprimez-la : seul son auteur ou le pasteur '
              'de la paroisse peut le faire.',
          GoYeLanguage.pcm:
              'Warning about duplicate number no stop you from saving — '
              'sometimes one family dey share one number. If na mistake, open '
              'am and delete am. Na only the person wey enter am or their '
              'parish pastor fit delete am.',
        },
        'helpWrongUnitTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'My converts went to the wrong parish',
          GoYeLanguage.yo: 'Àwọn ẹni mi lọ sí ìjọ tí kò tọ́',
          GoYeLanguage.ha: 'Wanda na ƙara sun shiga Ikilisiya marar kyau',
          GoYeLanguage.ig: 'Ndị m gbakwụnyere gara parish na-ezighi ezi',
          GoYeLanguage.fr: 'Mes convertis sont allés à la mauvaise paroisse',
          GoYeLanguage.pcm: 'My converts go wrong parish',
        },
        'helpWrongUnitBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Tell the helpdesk the name of the convert and the parish they '
              'should be under. Only your area leader or above can move a '
              'record between parishes, and they do it, not you — that is why '
              'nobody can quietly move another parish\'s data.',
          GoYeLanguage.yo:
              'Sọ orúkọ ẹni náà àti ìjọ tí ó yẹ kó wà fún ìrànwọ́. Olórí '
              'àgbègbè rẹ tàbí ẹni tó ga jù lè gbé ẹ́ lọ sí ìjọ mìíràn.',
          GoYeLanguage.ha:
              'Faɗa wa sunan mutumin da Ikilisiyar da ya kamata ya kasance. '
              'Shugaban yanki ne ko wanda ya fi shi zai iya canza matsaya.',
          GoYeLanguage.ig:
              'Gwa helpdesk aha onye ahụ na parish kwesịrị ịnọ. Naanị onye '
              'ndu mpaghara gị ma ọ bụ onye dị elu nwere ike ịkwaga ya.',
          GoYeLanguage.fr:
              'Indiquez au support le nom du converti et la paroisse '
              'correcte. Seul votre responsable de zone ou un niveau supérieur '
              'peut déplacer une fiche.',
          GoYeLanguage.pcm:
              'Tell helpdesk the convert name and the parish wey e suppose '
              'dey. Na only your area leader or person wey high pass am fit '
              'move record.',
        },
        'helpDeleteDataTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Someone asked me to delete their data',
          GoYeLanguage.yo: 'Ẹnìkan ní kí n pa dátà wọn rẹ́',
          GoYeLanguage.ha: 'Wani ya ce in goge bayanansa',
          GoYeLanguage.ig: 'Onye gwara m ka m hichapụ data ya',
          GoYeLanguage.fr: 'Quelqu\'un m\'a demandé de supprimer ses données',
          GoYeLanguage.pcm: 'Person ask me to delete their data',
        },
        'helpDeleteDataBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Open the convert and use "Remove my data". It erases the name, '
              'phone and address immediately and records on the audit trail '
              'that it was done — it asks why, so the church can show it acted '
              'on the request. Do it the day they ask, not later.',
          GoYeLanguage.yo:
              'Ṣí ẹni náà kí o sì lo "Yọ dátà mi kúrò". Yóò pa orúkọ, nọ́mbà '
              'àti àdírẹ́sì rẹ́ lẹ́sẹ̀kẹsẹ̀, yóò sì kọ ọ́ sínú àkọsílẹ̀. Ṣe é '
              'ní ọjọ́ tí wọ́n béèrè.',
          GoYeLanguage.ha:
              'Buɗe mutumin ka yi amfani da "Cire bayanana". Zai goge suna, '
              'lambar waya da adireshi nan take, kuma ya rubuta a tarihin '
              'dubawa. Yi shi ranar da aka nemi.',
          GoYeLanguage.ig:
              'Mepee onye ahụ ma jiri "Wepụ data m". Ọ na-ehichapụ aha, nọmba '
              'na adreesị ozugbo ma dekọọ ya na ndekọ nyocha.',
          GoYeLanguage.fr:
              'Ouvrez la fiche et utilisez « Supprimer mes données ». Le nom, '
              'le téléphone et l\'adresse sont effacés immédiatement et '
              'l\'opération est consignée. Faites-le le jour même.',
          GoYeLanguage.pcm:
              'Open the convert use "Remove my data". E go delete name, phone '
              'and address sharp sharp, and record am for audit. Do am the '
              'same day dem ask.',
        },
        'tourSkip': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Skip',
          GoYeLanguage.yo: 'Fò ó',
          GoYeLanguage.ha: 'Tsallake',
          GoYeLanguage.ig: 'Wụpụ',
          GoYeLanguage.fr: 'Passer',
          GoYeLanguage.pcm: 'Skip',
        },
        'tourNext': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Next',
          GoYeLanguage.yo: 'Tókàn',
          GoYeLanguage.ha: 'Na gaba',
          GoYeLanguage.ig: 'Ọzọ',
          GoYeLanguage.fr: 'Suivant',
          GoYeLanguage.pcm: 'Next',
        },
        'tourDone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Done',
          GoYeLanguage.yo: 'Ó ti tán',
          GoYeLanguage.ha: 'An gama',
          GoYeLanguage.ig: 'Emechara',
          GoYeLanguage.fr: 'Terminé',
          GoYeLanguage.pcm: 'Done',
        },
        'tourShowMe': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Show me',
          GoYeLanguage.yo: 'Fi mí hàn',
          GoYeLanguage.ha: 'Nuna mini',
          GoYeLanguage.ig: 'Gosi m',
          GoYeLanguage.fr: 'Montrez-moi',
          GoYeLanguage.pcm: 'Show me',
        },
        'tourAdminTotalsTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Everything, by country',
          GoYeLanguage.yo: 'Ohun gbogbo, ní orílẹ̀-èdè kọ̀ọ̀kan',
          GoYeLanguage.ha: 'Komai, bisa ga ƙasa',
          GoYeLanguage.ig: 'Ihe niile, site na mba',
          GoYeLanguage.fr: 'Tout, par pays',
          GoYeLanguage.pcm: 'Everything, by country',
        },
        'tourAdminTotalsBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Your dashboard starts with the grand total and then one card '
              'per country. Open a country to see its regions, and each region '
              'to see its provinces — down to the parish and the individual '
              'convert.',
          GoYeLanguage.yo:
              'Pátákó rẹ bẹ̀rẹ̀ pẹ̀lú àpapọ̀ gbogbo, lẹ́yìn náà káàdì kan fún '
              'orílẹ̀-èdè kọ̀ọ̀kan. Ṣí orílẹ̀-èdè láti rí àwọn ẹkùn rẹ̀.',
          GoYeLanguage.ha:
              'Allonka naka yana farawa da jimillar duka sannan kati ɗaya ga '
              'kowace ƙasa. Buɗe ƙasa don ganin yankunanta.',
          GoYeLanguage.ig:
              'Dashboard gị na-amalite na mkpokọta niile, tinye kaadị maka '
              'mba ọ bụla. Mepee mba ịhụ mpaghara ya.',
          GoYeLanguage.fr:
              'Votre tableau de bord commence par le total général puis une '
              'carte par pays. Ouvrez un pays pour ses régions.',
          GoYeLanguage.pcm:
              'Your dashboard start with the grand total, then one card for '
              'each country. Open country see the regions.',
        },
        'tourAdminCountryTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Converts per region',
          GoYeLanguage.yo: 'Iye àwọn ẹni ní ẹkùn kọ̀ọ̀kan',
          GoYeLanguage.ha: 'Masu tuba a kowane yanki',
          GoYeLanguage.ig: 'Ndị a tọghatara na mpaghara ọ bụla',
          GoYeLanguage.fr: 'Convertis par région',
          GoYeLanguage.pcm: 'Converts per region',
        },
        'tourAdminCountryBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Inside a country, regions are listed with their own totals side '
              'by side, so a region that is falling behind is visible without '
              'opening anything. Tap a number to see who those converts are.',
          GoYeLanguage.yo:
              'Nínú orílẹ̀-èdè, àwọn ẹkùn wà pẹ̀lú àpapọ̀ wọn lẹ́gbẹ̀ẹ́ ara '
              'wọn, kí ẹkùn tí ń dín kù lè hàn láìsí ṣíṣí ohunkóhun.',
          GoYeLanguage.ha:
              'A cikin ƙasa, ana lissafa yankuna da jimillarsu gefe da gefe, '
              'don a ga wanda ya koma baya ba tare da buɗe komai ba.',
          GoYeLanguage.ig:
              'N\'ime mba, a na-edepụta mpaghara na mkpokọta ha n\'akụkụ, ka '
              'ịhụ nke na-adalata na-enweghị imepe ihe ọ bụla.',
          GoYeLanguage.fr:
              'Dans un pays, les régions sont listées avec leurs totaux côte à '
              'côte : une région en retard se voit sans rien ouvrir.',
          GoYeLanguage.pcm:
              'Inside country, regions dey listed with their totals side by '
              'side, so you go see the one wey dey fall behind.',
        },
        'tourAdminUnitsTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Adding a unit',
          GoYeLanguage.yo: 'Fífi ẹ̀ka kún un',
          GoYeLanguage.ha: 'Ƙara rukuni',
          GoYeLanguage.ig: 'Itinye ngalaba',
          GoYeLanguage.fr: 'Ajouter une unité',
          GoYeLanguage.pcm: 'Add one unit',
        },
        'tourAdminUnitsBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'A new parish is added under its area, a new area under its zone. '
              'The app only offers the level below the one you opened, because '
              'a unit whose parent is two levels up has no valid path.',
          GoYeLanguage.yo:
              'A ó fi ìjọ tuntun kún àgbègbè rẹ̀, àgbègbè kún ẹkùn rẹ̀. '
              'App náà kì í fi ìpele tí kò tọ́ hàn.',
          GoYeLanguage.ha:
              'Ana ƙara sabon Ikilisiya a ƙarƙashin yankinsa, sabon yanki a '
              'ƙarƙashin shiyyarsa. Manhajar tana ba da matakin da ya dace kawai.',
          GoYeLanguage.ig:
              'A na-agbakwunye parish ọhụrụ n\'okpuru mpaghara ya, mpaghara '
              'n\'okpuru mpaghara ya. Ngwa na-enye naanị ọkwa kwesịrị ekwesị.',
          GoYeLanguage.fr:
              'Une nouvelle paroisse s\'ajoute sous son district, un district '
              'sous sa zone. L\'application ne propose que le niveau inférieur.',
          GoYeLanguage.pcm:
              'New parish dey go under the area, new area under the zone. App '
              'only show you the level wey correct.',
        },
        'tourAdminMessagesTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'What the SMS budget is being spent on',
          GoYeLanguage.yo: 'Ohun tí a ń ná owó SMS fún',
          GoYeLanguage.ha: 'Abin da ake kashe kuɗin SMS a kai',
          GoYeLanguage.ig: 'Ihe a na-eji ego SMS eme',
          GoYeLanguage.fr: 'À quoi sert le budget SMS',
          GoYeLanguage.pcm: 'Wetin the SMS money dey do',
        },
        'tourAdminFeedbackTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Reading what people send',
          GoYeLanguage.yo: 'Kíkà ohun tí àwọn ènìyàn rán',
          GoYeLanguage.ha: 'Karanta abin da mutane suka aika',
          GoYeLanguage.ig: 'Ịgụ ihe ndị mmadụ zitere',
          GoYeLanguage.fr: 'Lire ce que les gens envoient',
          GoYeLanguage.pcm: 'Read wetin people send',
        },
        'tourAdminFeedbackBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Every message a leader sends from the feedback screen lands '
              'here, newest unanswered first. Write the reply, then mark it '
              'answered — the person who reported it sees your reply on their '
              'own screen.',
          GoYeLanguage.yo:
              'Gbogbo ìdáhùn tí aṣáájú èyíkéyìí rán láti ojú-ìwé ìdáhùn wà níbí. '
              'Kọ ìdáhùn, kí o sì sàmì sí dáhùn — ẹni tí ó rò yóò rí i.',
          GoYeLanguage.ha:
              'Duk saƙon da shugaba ya aika daga shafin ra\'ayi na nan. Rubuta '
              'amsa, sannan ka yi alama an amsa — wanda ya kawo zai gan ta.',
          GoYeLanguage.ig:
              'Ozi ọ bụla onye ndu zitere site na nkwughachi na-abịa ebe a. Dee '
              'azịza, kaa akara azara — onye zitere ya ga-ahụ ya.',
          GoYeLanguage.fr:
              'Chaque message envoyé depuis l\'écran de retour arrive ici, les '
              'sans réponse en premier. Écrivez la réponse, puis marquez-la : '
              'l\'auteur la verra sur son propre écran.',
          GoYeLanguage.pcm:
              'Every message wey leader send from feedback screen dey land here. '
              'Write di reply, mark am answered — di person go see am.',
        },
        'tourAdminMessagesBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Every code, reminder and share link the system sends is counted '
              'here against the monthly cap. If the cap is reached, codes stop '
              'being sent — so a number climbing fast is worth reading before '
              'it becomes a login failure.',
          GoYeLanguage.yo:
              'Gbogbo kóòdù àti ìránnilétí tí ètò náà ń rán ni a kà síbí. Bí '
              'iye bá tán, kóòdù kò ní lọ mọ́.',
          GoYeLanguage.ha:
              'Duk lamba da tunatarwa da hanyar rabo da tsarin ke aikawa ana '
              'lissafa su a nan. Idan adadin ya ƙare, lambobi ba za su ƙara '
              'aikawa ba.',
          GoYeLanguage.ig:
              'A na-agụ koodu, ihe ncheta na njikọ nkesa niile a na-eziga ebe '
              'a. Ọ bụrụ na ego ahụ agwụ, koodu agaghị eziga ọzọ.',
          GoYeLanguage.fr:
              'Chaque code, rappel et lien de partage envoyé est compté ici. '
              'Une fois le plafond atteint, les codes ne partent plus.',
          GoYeLanguage.pcm:
              'Every code, reminder and share link the system send dey count '
              'here. If the cap reach, codes no go send again.',
        },
        'tourLeaderScopeTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'What you can see',
          GoYeLanguage.yo: 'Ohun tí o lè rí',
          GoYeLanguage.ha: 'Abin da za ka iya gani',
          GoYeLanguage.ig: 'Ihe ị nwere ike ịhụ',
          GoYeLanguage.fr: 'Ce que vous pouvez voir',
          GoYeLanguage.pcm: 'Wetin you fit see',
        },
        'tourLeaderScopeBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'You see your own unit and everything under it — never another '
              'leader\'s area and never the level above you. Each figure on the '
              'dashboard shows your own converts and the total including '
              'everything below you.',
          GoYeLanguage.yo:
              'O rí ẹ̀ka rẹ àti gbogbo ohun tó wà nísàlẹ̀ rẹ̀. Nọ́mbà kọ̀ọ̀kan '
              'fi tìrẹ hàn àti àpapọ̀ gbogbo.',
          GoYeLanguage.ha:
              'Kana ganin rukuninka da duk abin da ke ƙasa. Kowace lamba tana '
              'nuna naka da jimillar komai a ƙasa.',
          GoYeLanguage.ig:
              'Ị na-ahụ ngalaba gị na ihe niile dị n\'okpuru. Ọnụọgụ ọ bụla '
              'na-egosi nke gị na mkpokọta niile.',
          GoYeLanguage.fr:
              'Vous voyez votre unité et tout ce qui est en dessous. Chaque '
              'chiffre montre les vôtres et le total incluant le dessous.',
          GoYeLanguage.pcm:
              'You dey see your own unit and everything under am. Each number '
              'show your own and the total wey include everything under you.',
        },
        'tourLeaderAddConvertTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Adding a convert',
          GoYeLanguage.yo: 'Fífi ẹni kún un',
          GoYeLanguage.ha: 'Ƙara mai tuba',
          GoYeLanguage.ig: 'Itinye onye a tọghatara',
          GoYeLanguage.fr: 'Ajouter un converti',
          GoYeLanguage.pcm: 'Add one convert',
        },
        'tourLeaderAddConvertBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'The form takes under a minute: name, phone, where they are, and '
              'their agreement to be followed up. That last one is required — '
              'the church may not keep a record of someone who did not agree. '
              'It works with no network.',
          GoYeLanguage.yo:
              'Fọ́ọ̀mù náà kò ju ìṣẹ́jú kan: orúkọ, nọ́mbà, ibi tí wọ́n wà, '
              'àti ìfọwọ́sí wọn. Ìfọwọ́sí náà ṣe pàtàkì. Ó ń ṣiṣẹ́ láìsí '
              'nẹ́tíwọ́kì.',
          GoYeLanguage.ha:
              'Fom ɗin bai wuce minti ɗaya ba: suna, lamba, inda suke, da '
              'yardarsu. Yardar wajibi ce. Yana aiki ba tare da cibiyar '
              'sadarwa ba.',
          GoYeLanguage.ig:
              'Fọm ahụ anaghị agafe otu nkeji: aha, nọmba, ebe ha nọ, na '
              'nkweta ha. Nkweta ahụ dị mkpa. Ọ na-arụ ọrụ na-enweghị netwọkụ.',
          GoYeLanguage.fr:
              'Le formulaire prend moins d\'une minute : nom, téléphone, lieu '
              'et accord de suivi. Cet accord est obligatoire. Il fonctionne '
              'hors ligne.',
          GoYeLanguage.pcm:
              'The form no go pass one minute: name, phone, where dem dey, and '
              'say dem agree make we follow up. That agreement must be there. '
              'E dey work without network.',
        },
        'tourLeaderDrillDownTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Opening a number',
          GoYeLanguage.yo: 'Ṣíṣí nọ́mbà kan',
          GoYeLanguage.ha: 'Buɗe lamba',
          GoYeLanguage.ig: 'Imeghe ọnụọgụ',
          GoYeLanguage.fr: 'Ouvrir un chiffre',
          GoYeLanguage.pcm: 'Open one number',
        },
        'tourLeaderDrillDownBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Tap any figure to see the units behind it. A number you cannot '
              'open is a number you cannot act on, so every count on the '
              'dashboard leads to the list it came from.',
          GoYeLanguage.yo:
              'Tẹ nọ́mbà kankan láti rí àwọn ẹ̀ka tó wà lẹ́yìn rẹ̀.',
          GoYeLanguage.ha:
              'Danna kowace lamba don ganin rukunonin da ke bayanta.',
          GoYeLanguage.ig:
              'Pịa ọnụọgụ ọ bụla ịhụ ngalaba ndị dị n\'azụ ya.',
          GoYeLanguage.fr:
              'Touchez un chiffre pour voir les unités derrière lui.',
          GoYeLanguage.pcm:
              'Tap any number see the units wey dey behind am.',
        },
        'tourLeaderFollowupTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Follow-up that does not depend on memory',
          GoYeLanguage.yo: 'Ìtẹ̀lé tí kò gbára lé ìrántí',
          GoYeLanguage.ha: 'Bin diddige da bai dogara da tunawa ba',
          GoYeLanguage.ig: 'Nsochi nke na-adabereghị na ncheta',
          GoYeLanguage.fr: 'Un suivi qui ne dépend pas de la mémoire',
          GoYeLanguage.pcm: 'Follow-up wey no depend on memory',
        },
        'tourLeaderFollowupBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Day 1 call, Day 3 pray, Day 7 visit: the tasks appear on their '
              'day for whoever is assigned. When one is overdue the app says so '
              'before it escalates to you, so a soul quietly dropped is visible.',
          GoYeLanguage.yo:
              'Ìpè ọjọ́ 1, àdúrà ọjọ́ 3, ìbẹ̀wò ọjọ́ 7: àwọn iṣẹ́ náà farahàn '
              'ní ọjọ́ wọn. Bí ó bá kọjá àkókò, app máa ń sọ fún ọ.',
          GoYeLanguage.ha:
              'Kira ranar 1, addu\'a ranar 3, ziyara ranar 7: ayyukan suna '
              'bayyana ranarsu. Idan ya wuce lokaci, manhajar tana gaya maka.',
          GoYeLanguage.ig:
              'Oku ụbọchị 1, ekpere ụbọchị 3, nleta ụbọchị 7: ọrụ ndị ahụ '
              'na-apụta n\'ụbọchị ha. Ọ bụrụ na oge agafe, ngwa na-agwa gị.',
          GoYeLanguage.fr:
              'Appel J1, prière J3, visite J7 : les tâches apparaissent le '
              'jour prévu. En retard, l\'application vous le signale.',
          GoYeLanguage.pcm:
              'Day 1 call, Day 3 pray, Day 7 visit: the work show up on the '
              'day. If e pass time, app go tell you.',
        },
        'tourParishAddConvertTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The 60-second form',
          GoYeLanguage.yo: 'Fọ́ọ̀mù ìṣẹ́jú 60',
          GoYeLanguage.ha: 'Fom na minti 60',
          GoYeLanguage.ig: 'Fọm nkeji 60',
          GoYeLanguage.fr: 'Le formulaire de 60 secondes',
          GoYeLanguage.pcm: 'The 60-second form',
        },
        'tourParishAddConvertBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Add a convert from the Converts screen with the big button. Only '
              'the name is strictly needed; everything else can be filled in '
              'later, and the record is never lost because the phone had no '
              'network.',
          GoYeLanguage.yo:
              'Fi ẹni kún un láti ojú-ìwé Converts pẹ̀lú bọ́tìnnì ńlá. Orúkọ '
              'nìkan ni ó ṣe pàtàkì jù.',
          GoYeLanguage.ha:
              'Ƙara mai tuba daga allon Converts da babban maɓalli. Suna ne kawai '
              'ake bukata sosai.',
          GoYeLanguage.ig:
              'Tinye onye ọhụrụ site na ihuenyo Converts na nnukwu bọtịnụ. Naanị '
              'aha ka a chọrọ nke ukwuu.',
          GoYeLanguage.fr:
              'Ajoutez un converti depuis l\'écran Convertis avec le grand '
              'bouton. Seul le nom est indispensable.',
          GoYeLanguage.pcm:
              'Add convert from the Converts screen with the big button. Na '
              'only the name you must put.',
        },
        'tourParishFollowupTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Today\'s list',
          GoYeLanguage.yo: 'Àkójọ ọjọ́ òní',
          GoYeLanguage.ha: 'Jerin yau',
          GoYeLanguage.ig: 'Ndepụta taa',
          GoYeLanguage.fr: 'La liste du jour',
          GoYeLanguage.pcm: 'Today list',
        },
        'tourParishFollowupBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Open "Today" each morning. Each row is one person and one action '
              'with their phone number: call, pray, visit. Mark it done and the '
              'next one appears on its day.',
          GoYeLanguage.yo:
              'Ṣí "Today" ní àárọ̀ ọjọ́ kọ̀ọ̀kan. Ìlà kọ̀ọ̀kan ni ẹnìkan àti '
              'iṣẹ́ kan pẹ̀lú nọ́mbà wọn.',
          GoYeLanguage.ha:
              'Buɗe "Today" kowace safiya. Kowane layi mutum ɗaya ne da aiki '
              'ɗaya tare da lambarsa.',
          GoYeLanguage.ig:
              'Mepee "Today" kwa ụtụtụ. Ahịrị ọ bụla bụ otu onye na otu ọrụ na '
              'nọmba ya.',
          GoYeLanguage.fr:
              'Ouvrez « Aujourd\'hui » chaque matin. Chaque ligne est une '
              'personne, une action et son numéro.',
          GoYeLanguage.pcm:
              'Open "Today" every morning. Each line na one person and one work '
              'with their number.',
        },
        'tourParishMembersTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Planted converts become members',
          GoYeLanguage.yo: 'Àwọn ẹni tí a gbìn di ọmọ ìjọ',
          GoYeLanguage.ha: 'Waɗanda aka dasa sun zama membobi',
          GoYeLanguage.ig: 'Ndị a kụrụ aghọọ ndị otu',
          GoYeLanguage.fr: 'Les convertis plantés deviennent membres',
          GoYeLanguage.pcm: 'Planted converts become members',
        },
        'tourParishMembersBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'When a convert reaches Planted, one tap promotes them to the '
              'member register — the same person, not a second record. The '
              'member list is what you report to the area.',
          GoYeLanguage.yo:
              'Nígbà tí ẹni kan dé Planted, tẹ̀ẹ́ kan ún gbé wọn lọ sí '
              'àkójọ ọmọ ìjọ. Ẹni kan náà ni, kì í ṣe ẹlòmíràn.',
          GoYeLanguage.ha:
              'Idan mai tuba ya kai Planted, danna ɗaya ka mayar da shi cikin '
              'jerin membobi. Mutum ɗaya ne, ba na biyu ba.',
          GoYeLanguage.ig:
              'Mgbe onye rutere Planted, otu ọpịpị na-ebugharị ha na ndekọ ndị '
              'otu. Otu onye ahụ, ọ bụghị nke abụọ.',
          GoYeLanguage.fr:
              'Quand un converti atteint « Planté », un geste le passe au '
              'registre des membres : la même personne, pas une seconde fiche.',
          GoYeLanguage.pcm:
              'When convert reach Planted, one tap move am to member register. '
              'Na the same person, not second record.',
        },
        'tourParishOfflineTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Working without network',
          GoYeLanguage.yo: 'Ṣiṣẹ́ láìsí nẹ́tíwọ́kì',
          GoYeLanguage.ha: 'Aiki ba tare da cibiyar sadarwa ba',
          GoYeLanguage.ig: 'Ịrụ ọrụ na-enweghị netwọkụ',
          GoYeLanguage.fr: 'Travailler sans réseau',
          GoYeLanguage.pcm: 'Work without network',
        },
        'tourParishOfflineBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Everything you add is saved on the phone first. The badge shows '
              'what is waiting; it sends by itself when signal returns. Do not '
              'add the same person again because you cannot see them on the '
              'server yet.',
          GoYeLanguage.yo:
              'Gbogbo ohun tí o fi kún un ni a fi pamọ́ sínú fọ́nù. Àmì náà '
              'sọ ohun tí ń dúró. Má ṣàfikún ẹni kan lẹ́ẹ̀mejì.',
          GoYeLanguage.ha:
              'Duk abin da ka ƙara ana ajiye shi a waya. Alamar tana nuna abin '
              'da ke jira. Kada ka sake ƙara mutum ɗaya.',
          GoYeLanguage.ig:
              'A na-echekwa ihe niile ị gbakwụnyere na ekwentị. Akara ahụ '
              'na-egosi ihe na-eche. Emeghachila tinye otu onye ọzọ.',
          GoYeLanguage.fr:
              'Tout est enregistré sur le téléphone d\'abord. Le badge montre '
              'ce qui attend. N\'ajoutez pas la même personne deux fois.',
          GoYeLanguage.pcm:
              'Everything you add dey save for phone first. The badge show wetin '
              'dey wait. No add the same person again.',
        },
        'tourWorkerAddTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Add the person you just spoke to',
          GoYeLanguage.yo: 'Fi ẹni tí o ṣẹ̀ṣẹ̀ bá sọ̀rọ̀ kún un',
          GoYeLanguage.ha: 'Ƙara wanda ka yi magana da shi yanzu',
          GoYeLanguage.ig: 'Tinye onye ị gwara okwu ugbu a',
          GoYeLanguage.fr: 'Ajoutez la personne que vous venez de voir',
          GoYeLanguage.pcm: 'Add the person you just talk to',
        },
        'tourWorkerAddBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'Tap the big button on the Converts screen. Name, phone, and '
              'their agreement to be contacted: that is enough. You do not need '
              'signal, and you do not need to ask them twice.',
          GoYeLanguage.yo:
              'Tẹ bọ́tìnnì ńlá lórí ojú-ìwé Converts. Orúkọ, nọ́mbà àti '
              'ìfọwọ́sí wọn: ìyẹn tó.',
          GoYeLanguage.ha:
              'Danna babban maɓalli a allon Converts. Suna, lamba da yardarsu: '
              'ya isa.',
          GoYeLanguage.ig:
              'Pịa nnukwu bọtịnụ na ihuenyo Converts. Aha, nọmba na nkweta ha: '
              'nke ahụ ezuola.',
          GoYeLanguage.fr:
              'Touchez le grand bouton de l\'écran Convertis. Nom, téléphone et '
              'accord : cela suffit.',
          GoYeLanguage.pcm:
              'Tap the big button on Converts screen. Name, phone and their '
              'agreement: that one dey enough.',
        },
        'tourWorkerTodayTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Your follow-up for today',
          GoYeLanguage.yo: 'Ìtẹ̀lé rẹ fún òní',
          GoYeLanguage.ha: 'Bin diddigenka na yau',
          GoYeLanguage.ig: 'Nsochi gị maka taa',
          GoYeLanguage.fr: 'Votre suivi du jour',
          GoYeLanguage.pcm: 'Your follow-up for today',
        },
        'tourWorkerTodayBody': <GoYeLanguage, String>{
          GoYeLanguage.en:
              'The Today tab is your list: who to call, who to pray for, who to '
              'visit. Mark each one done so the pastor can see the person was '
              'not forgotten.',
          GoYeLanguage.yo:
              'Ẹ̀ka Today ni àkójọ rẹ: ẹni tí o máa pè, ẹni tí o máa gbàdúrà '
              'fún, ẹni tí o máa bẹ̀wò. Sàmì sí kọ̀ọ̀kan bí ó ti tán.',
          GoYeLanguage.ha:
              'Sashin Today shine jerinka: wanda za ka kira, wanda za ka yi '
              'addu\'a, wanda za ka ziyarta. Yi wa kowanne alama.',
          GoYeLanguage.ig:
              'Taabụ Today bụ ndepụta gị: onye ị ga-akpọ, onye ị ga-ekpele, '
              'onye ị ga-eleta. Kaa akara na nke ọ bụla.',
          GoYeLanguage.fr:
              'L\'onglet Aujourd\'hui est votre liste : qui appeler, pour qui '
              'prier, qui visiter. Cochez chaque tâche faite.',
          GoYeLanguage.pcm:
              'Today tab na your list: who to call, who to pray for, who to '
              'visit. Mark each one when you done.',
        },

        'editDecisionTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Edit decision',
          GoYeLanguage.yo: 'Ṣe àtúnṣe ìpinnu',
          GoYeLanguage.ha: 'Gyara shawara',
          GoYeLanguage.ig: 'Dezie mkpebi',
          GoYeLanguage.fr: 'Modifier la décision',
          GoYeLanguage.pcm: 'Edit di decision',
        },
        'stageNotesOnly': <GoYeLanguage, String>{
          GoYeLanguage.en: 'You can change the stage and the notes. The other details are read-only for you.',
          GoYeLanguage.yo: 'O lè yí ìpele àti àkíyèsí padà. Àwọn ìsọfúnni yòókù jẹ́ ka nìkan fún ọ.',
          GoYeLanguage.ha: 'Kana iya canza mataki da bayanin kula kawai. Sauran bayanai ba za ka iya canza su ba.',
          GoYeLanguage.ig: 'Ị nwere ike ịgbanwe ọkwa na ndetu naanị. Ozi ndị ọzọ bụ naanị ịgụ maka gị.',
          GoYeLanguage.fr: 'Vous pouvez modifier l’étape et les notes. Les autres informations sont en lecture seule pour vous.',
          GoYeLanguage.pcm: 'You fit change di stage and di notes only. Di oda details na read-only for you.',
        },
        'fieldName': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Full name',
          GoYeLanguage.yo: 'Orúkọ kíkún',
          GoYeLanguage.ha: 'Cikakken suna',
          GoYeLanguage.ig: 'Aha zuru oke',
          GoYeLanguage.fr: 'Nom complet',
          GoYeLanguage.pcm: 'Full name',
        },
        'fieldStage': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Stage',
          GoYeLanguage.yo: 'Ìpele',
          GoYeLanguage.ha: 'Mataki',
          GoYeLanguage.ig: 'Ọkwa',
          GoYeLanguage.fr: 'Étape',
          GoYeLanguage.pcm: 'Stage',
        },
        'fieldStatus': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Status',
          GoYeLanguage.yo: 'Ipò',
          GoYeLanguage.ha: 'Matsayi',
          GoYeLanguage.ig: 'Ọnọdụ',
          GoYeLanguage.fr: 'Statut',
          GoYeLanguage.pcm: 'Status',
        },
        'statusActive': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Active',
          GoYeLanguage.yo: 'Ń ṣiṣẹ́',
          GoYeLanguage.ha: 'Mai aiki',
          GoYeLanguage.ig: 'Na-arụ ọrụ',
          GoYeLanguage.fr: 'Actif',
          GoYeLanguage.pcm: 'Active',
        },
        'statusInactive': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Inactive',
          GoYeLanguage.yo: 'Kò ṣiṣẹ́',
          GoYeLanguage.ha: 'Ba ya aiki',
          GoYeLanguage.ig: 'Anaghị arụ ọrụ',
          GoYeLanguage.fr: 'Inactif',
          GoYeLanguage.pcm: 'Inactive',
        },
        'fieldNotes': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Notes',
          GoYeLanguage.yo: 'Àkíyèsí',
          GoYeLanguage.ha: 'Bayanin kula',
          GoYeLanguage.ig: 'Ndetu',
          GoYeLanguage.fr: 'Notes',
          GoYeLanguage.pcm: 'Notes',
        },
        'refusedOutOfScope': <GoYeLanguage, String>{
          GoYeLanguage.en: 'This change was refused. This person or parish is outside your area, so it was not saved.',
          GoYeLanguage.yo: 'A kọ àtúnṣe yìí. Ènìyàn tàbí ìjọ yìí kò sí nínú agbègbè rẹ, nítorí náà a kò fi pamọ́.',
          GoYeLanguage.ha: 'An ƙi wannan canjin. Wannan mutum ko cocin ba suna cikin yankinka ba, don haka ba a adana shi ba.',
          GoYeLanguage.ig: 'A jụrụ mgbanwe a. Onye a ma ọ bụ parish a adịghị n’ime mpaghara gị, ya mere ejighị ya chekwa.',
          GoYeLanguage.fr: 'Cette modification a été refusée. Cette personne ou cette paroisse est hors de votre périmètre, elle n’a donc pas été enregistrée.',
          GoYeLanguage.pcm: 'Dem no accept dis change. Di person or parish no dey under your area, so e no save.',
        },
        'refusedGone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'This record no longer exists, so the change could not be saved.',
          GoYeLanguage.yo: 'Àkọsílẹ̀ yìí kò sí mọ́, nítorí náà a kò lè fipamọ́ àtúnṣe náà.',
          GoYeLanguage.ha: 'Wannan bayanin ba ya ƙara wanzuwa ba, don haka ba a iya adana canjin ba.',
          GoYeLanguage.ig: 'Ndekọ a adịghịzi, ya mere enweghị ike ichekwa mgbanwe a.',
          GoYeLanguage.fr: 'Cet enregistrement n’existe plus, la modification n’a donc pas pu être enregistrée.',
          GoYeLanguage.pcm: 'Dis record no dey again, so we no fit save di change.',
        },
        'refusedGeneric': <GoYeLanguage, String>{
          GoYeLanguage.en: 'The change could not be saved. Please try again.',
          GoYeLanguage.yo: 'A kò lè fipamọ́ àtúnṣe náà. Jọ̀wọ́ gbìyànjú lẹ́ẹ̀kansi.',
          GoYeLanguage.ha: 'Ba a iya adana canjin ba. Don Allah a sake gwadawa.',
          GoYeLanguage.ig: 'Enweghị ike ichekwa mgbanwe a. Biko nwalee ọzọ.',
          GoYeLanguage.fr: 'La modification n’a pas pu être enregistrée. Veuillez réessayer.',
          GoYeLanguage.pcm: 'We no fit save di change. Abeg try again.',
        },
        'refusedTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Not saved',
          GoYeLanguage.yo: 'Kò fipamọ́',
          GoYeLanguage.ha: 'Ba a adana ba',
          GoYeLanguage.ig: 'Ejighị ya chekwa',
          GoYeLanguage.fr: 'Non enregistré',
          GoYeLanguage.pcm: 'Dem no save am',
        },
        'dismissNotice': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Dismiss',
          GoYeLanguage.yo: 'Pa á rẹ́',
          GoYeLanguage.ha: 'Rufe',
          GoYeLanguage.ig: 'Hichapụ',
          GoYeLanguage.fr: 'Ignorer',
          GoYeLanguage.pcm: 'Dismiss',
        },
        'reassignNothingChanged': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Choose a different parish or worker to reassign.',
          GoYeLanguage.yo: 'Yan ẹ̀ka tàbí òṣìṣẹ́ mìíràn láti tún yàn.',
          GoYeLanguage.ha: 'Zaɓi wata coci ko wani ma’aikaci don sake sanyawa.',
          GoYeLanguage.ig: 'Họrọ parish ma ọ bụ onye ọrụ ọzọ iji nye ya ọzọ.',
          GoYeLanguage.fr: 'Choisissez une autre paroisse ou un autre responsable pour réattribuer.',
          GoYeLanguage.pcm: 'Pick different parish or worker to reassign am.',
        },
        'reassignConfirmTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Reassign this decision?',
          GoYeLanguage.yo: 'Ṣé o fẹ́ tún ìpinnu yìí yàn?',
          GoYeLanguage.ha: 'Shin kana son sake sanya wannan shawara?',
          GoYeLanguage.ig: 'Ị chọrọ ịnye mkpebi a ọzọ?',
          GoYeLanguage.fr: 'Réattribuer cette décision ?',
          GoYeLanguage.pcm: 'You sure say you want reassign dis decision?',
        },
        'reassignConfirmBody': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Open follow-up tasks move to the new worker, and the new worker and the receiving pastor are notified.',
          GoYeLanguage.yo: 'Àwọn iṣẹ́ ìtẹ̀lé tí kò tí ì parí yóò lọ sí òṣìṣẹ́ tuntun, a ó sì sọ fún òun àti olùṣọ́-àgùntàn ẹ̀ka tuntun.',
          GoYeLanguage.ha: 'Ayyukan bibiya da ba a gama ba za su koma ga sabon ma’aikaci, kuma za a sanar da shi da fasto na cocin da za a mika wa.',
          GoYeLanguage.ig: 'Ọrụ nlekọta ndị emeghị ga-aga onye ọrụ ọhụrụ, a ga-agwa onye ahụ na onye ụkọchukwu parish ahụ.',
          GoYeLanguage.fr: 'Les suivis encore ouverts passeront au nouveau responsable, qui et le pasteur de la paroisse d’accueil seront prévenus.',
          GoYeLanguage.pcm: 'Di follow-up tasks wey never finish go move go di new worker, and di new worker and di pastor for di receiving parish go get notification.',
        },
        'reassignConfirmAction': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Reassign',
          GoYeLanguage.yo: 'Tún yàn',
          GoYeLanguage.ha: 'Sake sanya',
          GoYeLanguage.ig: 'Nye ọzọ',
          GoYeLanguage.fr: 'Réattribuer',
          GoYeLanguage.pcm: 'Reassign',
        },
        'reassignTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Reassign decision',
          GoYeLanguage.yo: 'Tún ìpinnu yàn',
          GoYeLanguage.ha: 'Sake sanya shawara',
          GoYeLanguage.ig: 'Nye mkpebi ọzọ',
          GoYeLanguage.fr: 'Réattribuer la décision',
          GoYeLanguage.pcm: 'Reassign decision',
        },
        'reassignParish': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Receiving parish',
          GoYeLanguage.yo: 'Ẹ̀ka tí ń gbà',
          GoYeLanguage.ha: 'Cocin da za a mika wa',
          GoYeLanguage.ig: 'Parish na-anata',
          GoYeLanguage.fr: 'Paroisse d’accueil',
          GoYeLanguage.pcm: 'Receiving parish',
        },
        'reassignWorker': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Follow-up worker',
          GoYeLanguage.yo: 'Òṣìṣẹ́ ìtẹ̀lé',
          GoYeLanguage.ha: 'Ma’aikacin bibiya',
          GoYeLanguage.ig: 'Onye ọrụ nlekọta',
          GoYeLanguage.fr: 'Responsable du suivi',
          GoYeLanguage.pcm: 'Follow-up worker',
        },
        'reassignContinue': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Continue',
          GoYeLanguage.yo: 'Tẹ̀síwájú',
          GoYeLanguage.ha: 'Ci gaba',
          GoYeLanguage.ig: 'Gaa n’ihu',
          GoYeLanguage.fr: 'Continuer',
          GoYeLanguage.pcm: 'Continue',
        },
        'savedOnPhone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Saved on this phone. It will reach the server when you are online.',
          GoYeLanguage.yo: 'A fipamọ́ sórí fóònù yìí. Yóò dé orí ẹ̀rọ nígbà tí o bá wà lórí ayélujára.',
          GoYeLanguage.ha: 'An adana a wannan wayar. Zai isa uwar garke idan ka kasance kan layi.',
          GoYeLanguage.ig: 'Echekwara ya n’ekwentị a. Ọ ga-aba n’usoro mgbe ị nọ n’ịntanetị.',
          GoYeLanguage.fr: 'Enregistré sur ce téléphone. Il sera envoyé au serveur dès que vous serez en ligne.',
          GoYeLanguage.pcm: 'E don save for dis phone. E go reach di server as soon as you online.',
        },
        'changesSaved': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Changes saved.',
          GoYeLanguage.yo: 'A ti fipamọ́ àtúnṣe.',
          GoYeLanguage.ha: 'An adana canje-canje.',
          GoYeLanguage.ig: 'Echekwara mgbanwe.',
          GoYeLanguage.fr: 'Modifications enregistrées.',
          GoYeLanguage.pcm: 'Change don save.',
        },
        'reassignedDone': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Decision reassigned. The new worker has been notified.',
          GoYeLanguage.yo: 'A ti tún ìpinnu yàn. A ti sọ fún òṣìṣẹ́ tuntun.',
          GoYeLanguage.ha: 'An sake sanya shawarar. An sanar da sabon ma’aikaci.',
          GoYeLanguage.ig: 'Enyela mkpebi ọzọ. Agwala onye ọrụ ọhụrụ.',
          GoYeLanguage.fr: 'Décision réattribuée. Le nouveau responsable a été prévenu.',
          GoYeLanguage.pcm: 'Decision don reassign. New worker don get notification.',
        },
        'nothingChanged': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing has changed.',
          GoYeLanguage.yo: 'Kò sí àyípadà kankan.',
          GoYeLanguage.ha: 'Babu abin da ya canza.',
          GoYeLanguage.ig: 'Ihe adịghị agbanwe.',
          GoYeLanguage.fr: 'Rien n’a changé.',
          GoYeLanguage.pcm: 'Nothing don change.',
        },
        'editDecision': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Edit',
          GoYeLanguage.yo: 'Ṣàtúnṣe',
          GoYeLanguage.ha: 'Gyara',
          GoYeLanguage.ig: 'Dezie',
          GoYeLanguage.fr: 'Modifier',
          GoYeLanguage.pcm: 'Edit',
        },
        'reassignDecision': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Reassign',
          GoYeLanguage.yo: 'Tún yàn',
          GoYeLanguage.ha: 'Sake sanya',
          GoYeLanguage.ig: 'Nye ọzọ',
          GoYeLanguage.fr: 'Réattribuer',
          GoYeLanguage.pcm: 'Reassign',
        },
        'notificationsTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Notifications',
          GoYeLanguage.yo: 'Àwọn ìfitónilétí',
          GoYeLanguage.ha: 'Sanarwa',
          GoYeLanguage.ig: 'Ozi',
          GoYeLanguage.fr: 'Notifications',
          GoYeLanguage.pcm: 'Notifications',
        },
        'notificationsEmpty': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Nothing new for you.',
          GoYeLanguage.yo: 'Kò sí ohun tuntun fún ọ.',
          GoYeLanguage.ha: 'Babu wani sabon abu a gare ka.',
          GoYeLanguage.ig: 'Enweghị ihe ọhụrụ maka gị.',
          GoYeLanguage.fr: 'Rien de nouveau pour vous.',
          GoYeLanguage.pcm: 'Nothing new for you.',
        },
        'notificationsLoadError': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Could not load notifications. Pull down to try again.',
          GoYeLanguage.yo: 'A kò lè ka àwọn ìfitónilétí. Fa sísàlẹ̀ láti gbìyànjú lẹ́ẹ̀kansi.',
          GoYeLanguage.ha: 'Ba a iya loda sanarwa ba. Ja ƙasa don sake gwadawa.',
          GoYeLanguage.ig: 'Enweghị ike ibudata ozi. Dọpụ ala ka ịnwalee ọzọ.',
          GoYeLanguage.fr: 'Impossible de charger les notifications. Tirez vers le bas pour réessayer.',
          GoYeLanguage.pcm: 'We no fit load notifications. Pull down try again.',
        },
        'notifReassignedToYou': <GoYeLanguage, String>{
          GoYeLanguage.en: 'A decision was reassigned to you',
          GoYeLanguage.yo: 'A fi ìpinnu kan lé ọ lọ́wọ́',
          GoYeLanguage.ha: 'An mika maka ku shawara',
          GoYeLanguage.ig: 'Enyela gị mkpebi',
          GoYeLanguage.fr: 'Une décision vous a été attribuée',
          GoYeLanguage.pcm: 'Dem assign one decision to you',
        },
        'notifReassignedToParish': <GoYeLanguage, String>{
          GoYeLanguage.en: 'A decision was sent to your parish',
          GoYeLanguage.yo: 'A fi ìpinnu ránṣẹ́ sí ẹ̀ka rẹ',
          GoYeLanguage.ha: 'An aika shawara zuwa cocin ku',
          GoYeLanguage.ig: 'Ezipụla mkpebi na parish gị',
          GoYeLanguage.fr: 'Une décision a été envoyée à votre paroisse',
          GoYeLanguage.pcm: 'Dem send one decision to your parish',
        },
        'notifOther': <GoYeLanguage, String>{
          GoYeLanguage.en: 'New notification',
          GoYeLanguage.yo: 'Ìfitónilétí tuntun',
          GoYeLanguage.ha: 'Sabuwar sanarwa',
          GoYeLanguage.ig: 'Ozi ọhụrụ',
          GoYeLanguage.fr: 'Nouvelle notification',
          GoYeLanguage.pcm: 'New notification',
        },
        'markRead': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Mark as read',
          GoYeLanguage.yo: 'Samisí pé a ti kà',
          GoYeLanguage.ha: 'Alamar an karanta',
          GoYeLanguage.ig: 'Kpọọ ka agụrụ',
          GoYeLanguage.fr: 'Marquer comme lu',
          GoYeLanguage.pcm: 'Mark as read',
        },
        'openDecision': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Open decision',
          GoYeLanguage.yo: 'Ṣí ìpinnu',
          GoYeLanguage.ha: 'Buɗe shawara',
          GoYeLanguage.ig: 'Mepee mkpebi',
          GoYeLanguage.fr: 'Ouvrir la décision',
          GoYeLanguage.pcm: 'Open decision',
        },
        'editMemberTitle': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Edit member',
          GoYeLanguage.yo: 'Ṣàtúnṣe ọmọ ìjọ',
          GoYeLanguage.ha: 'Gyara memba',
          GoYeLanguage.ig: 'Dezie onye otu',
          GoYeLanguage.fr: 'Modifier le membre',
          GoYeLanguage.pcm: 'Edit member',
        },
        'signOutBlocked': <GoYeLanguage, String>{
          GoYeLanguage.en: 'Sign-out needs a connection first, so this phone can stop receiving your notifications. Connect and try again.',
          GoYeLanguage.yo: 'Láti jáde, o nílò asopọ̀ ayélujára kí fóònù yìí lè dáwọ́ ìfitónilétí rẹ dúró. Sopọ̀ kí o sì tún gbìyànjú.',
          GoYeLanguage.ha: 'Fita yana buƙatar haɗin intanet, don wayar nan ta daina karɓar sanarwarku tukuna. Haɗa ka sake gwadawa.',
          GoYeLanguage.ig: 'Ịpụ na-achọ njikọ ịntanetị, ka ekwentị a wee kwụsị ịnata ozi gị. Jikọọ ma nwalee ọzọ.',
          GoYeLanguage.fr: 'La déconnexion nécessite une connexion, pour que ce téléphone cesse de recevoir vos notifications. Connectez-vous et réessayez.',
          GoYeLanguage.pcm: 'Sign out need internet first, so dis phone fit stop to dey get your notifications. Connect and try again.',
        },
      };

  /// Strings for [key] as `{placeholder}` — e.g. `get('escalatedCount',
  /// {'count': '3'})`. A placeholder with no value is left visible rather than
  /// silently dropped, so a missing argument shows up in review instead of
  /// producing a sentence that reads almost right.
  String get(String key, [Map<String, Object?>? params]) {
    // Not `raw`: that is this class's method, and a local of the same name makes
    // the call on the next line illegal.
    final String template = raw(key);
    if (params == null || params.isEmpty || !template.contains('{')) {
      return template;
    }
    String out = template;
    params.forEach((String name, Object? value) {
      out = out.replaceAll('{$name}', '$value');
    });
    return out;
  }

  /// The string as written, without substitution. Used by the tests that check
  /// placeholder parity across languages.
  String raw(String key) =>
      values[key]?[language] ?? values[key]?[GoYeLanguage.en] ?? key;

  /// Keys whose [language] text is missing. Empty is the only acceptable answer
  /// and a test asserts it for every language.
  static List<String> missing(GoYeLanguage language) => values.entries
      .where((MapEntry<String, Map<GoYeLanguage, String>> e) =>
          e.value[language] == null)
      .map((MapEntry<String, Map<GoYeLanguage, String>> e) => e.key)
      .toList();

  /// The `Intl` locale to use for numbers and month names.
  ///
  /// Falls back to the bare language subtag (`fr`, `en`) when we ship a variant
  /// `Intl` has no data for — `pcm_NG` and `yo_NG` are both missing from the
  /// package's default data, and asking for them throws at runtime. The words on
  /// screen are ours either way; only the separators and the month names come
  /// from `Intl`, and a bare `en` month name is better than a crash.
  String get _intlLocale {
    final String name = language.localeName;
    return intlInitialised.contains(name) ? name : language.tag;
  }

  /// Localised numbers and dates.
  ///
  /// Wired to `Intl`'s default locale so that a French screen shows `1 234` and
  /// `07/12/2027` rather than `1,234` and `12/07/2027` — an ambiguity that has
  /// put the wrong date on a follow-up before. The formatters are created per
  /// call because the app has one language at a time and a cached format would
  /// have to be invalidated on every switch.
  NumberFormat get numberFormat {
    initialiseDateFormatting();
    return NumberFormat.decimalPattern(_intlLocale);
  }

  DateFormat dateFormat({String pattern = 'd MMM y'}) {
    initialiseDateFormatting();
    return DateFormat(pattern, _intlLocale);
  }
}

/// Locales whose `Intl` data is loaded. `DateFormat` throws if asked for a
/// locale that was never initialised, and the app formats dates in list rows,
/// so this runs once before the first format and is then free.
bool _dateFormattingReady = false;

void initialiseDateFormatting() {
  if (_dateFormattingReady) return;
  _dateFormattingReady = true;
  // The app's own words come from [Strings]; this only supplies month names and
  // digit grouping for the six languages we ship.
  initializeDateFormatting();
}

/// Locale names whose data `intl`'s default (non-`all_locales`) import provides.
/// Anything else falls back to its language subtag — see [Strings._intlLocale].
const Set<String> intlInitialised = <String>{
  'en',
  'en_NG',
  'fr',
  'fr_FR',
};

/// Current UI language. Persisted by the shell; defaults to English, or to the
/// device language when the device speaks one we ship.
class LanguageController extends Notifier<GoYeLanguage> {
  static const String _key = 'ui_language';

  @override
  GoYeLanguage build() => GoYeLanguage.en;

  /// Loads the saved choice, falling back to the device locale on first run.
  ///
  /// A parish pastor in Ibadan whose phone is set to Yoruba should not have to
  /// find the language menu before the app speaks to him.
  Future<void> load({Locale? deviceLocale}) async {
    final LocalStore store = ref.read(localStoreProvider);
    await store.open();
    final Object? saved = await store.read(_key);
    if (saved is String) {
      state = GoYeLanguage.fromApiCode(saved);
    } else {
      state = GoYeLanguage.fromDeviceLocale(deviceLocale);
    }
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

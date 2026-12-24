import 'package:flutter_test/flutter_test.dart';
import 'package:goye/common/language.dart';
import 'package:goye/data/helpdesk.dart';
import 'package:goye/features/help/help_content.dart';
import 'package:goye/router/app_router.dart';

/// Phase 7.1 — the tour and the help screen, checked as content.
///
/// There is no rendering here on purpose. The questions that matter are: does
/// every role get a tour, does every step point at a screen that exists, is
/// every word translated into all six languages, and does the helpdesk link
/// build correctly from a number a build script might format badly. A widget
/// test would prove the card builds and would answer none of them.
void main() {
  const List<String> allRoles = <String>[
    'ADMIN',
    'COUNTRY_LEADER',
    'REGION_LEADER',
    'PROVINCE_LEADER',
    'ZONE_LEADER',
    'AREA_LEADER',
    'PARISH_PASTOR_ADMIN',
    'SOUL_WINNER',
    'FOLLOWUP_WORKER',
  ];

  group('tours', () {
    test('every role the API defines gets a tour', () {
      for (final String role in allRoles) {
        expect(
          Tours.forRole(role),
          isNotNull,
          reason: '$role has no tour — a new role would land on a dashboard '
              'with no explanation of what it can see',
        );
      }
    });

    test('every tour has at least two steps and every step a route', () {
      for (final RoleTour tour in Tours.all) {
        expect(
          tour.steps.length,
          greaterThanOrEqualTo(2),
          reason: '${tour.role}: a one-step tour is a tooltip, not an induction',
        );
        for (final TourStep step in tour.steps) {
          expect(step.route.startsWith('/'), isTrue);
          expect(step.bodyKey, isNotEmpty);
        }
      }
    });

    test('every step navigates to a route that exists', () {
      // The routes the router actually registers. A tour that sends someone to
      // /convert (singular) is a 404 behind a friendly button.
      const Set<String> known = <String>{
        GoYeRoutes.splashPath,
        GoYeRoutes.loginPath,
        GoYeRoutes.changePasswordPath,
        GoYeRoutes.dashboardPath,
        GoYeRoutes.unitsPath,
        GoYeRoutes.convertsPath,
        GoYeRoutes.membersPath,
        GoYeRoutes.followupPath,
        GoYeRoutes.tractsPath,
        GoYeRoutes.messagesPath,
        GoYeRoutes.kpiReportPath,
        GoYeRoutes.feedbackPath,
        GoYeRoutes.featureRequestsPath,
        GoYeRoutes.feedbackInboxPath,
        GoYeRoutes.tourPath,
        GoYeRoutes.helpPath,
      };
      for (final RoleTour tour in Tours.all) {
        for (final TourStep step in tour.steps) {
          expect(known, contains(step.route),
              reason: '${tour.role} sends the user to ${step.route}');
        }
      }
    });

    test('an unknown role gets no tour rather than the wrong one', () {
      expect(Tours.forRole('SOME_NEW_ROLE'), isNull);
      expect(Tours.forRole(null), isNull);
      expect(Tours.forRole(''), isNull);
    });

    test('all five leader levels share the leader tour', () {
      for (final String role in <String>[
        'COUNTRY_LEADER',
        'REGION_LEADER',
        'PROVINCE_LEADER',
        'ZONE_LEADER',
        'AREA_LEADER',
      ]) {
        expect(Tours.forRole(role), same(Tours.leader));
      }
    });

    test('no tour declares a pattern instead of a role', () {
      // The assertion above passed for three commits while `Tours.leader.role`
      // was `*_LEADER`: the suffix rule caught every leader and hid the fact
      // that the field matched nothing. This checks the field itself, so a
      // tour whose `role` is not a real API role fails here rather than
      // silently relying on the fallback.
      final Set<String> apiRoles = <String>{
        'ADMIN',
        'COUNTRY_LEADER',
        'REGION_LEADER',
        'PROVINCE_LEADER',
        'ZONE_LEADER',
        'AREA_LEADER',
        'PARISH_PASTOR_ADMIN',
        'SOUL_WINNER',
        'FOLLOWUP_WORKER',
      };
      for (final RoleTour tour in Tours.all) {
        expect(tour.role, isNot(contains('*')));
        for (final String named in tour.role.split('|')) {
          expect(apiRoles, contains(named),
              reason: '${tour.role} is not a role the API issues');
        }
      }
      // And the field, not the fallback, is what resolves the first leader.
      expect(Tours.forRole('COUNTRY_LEADER'), same(Tours.leader));
      for (final RoleTour tour in Tours.all) {
        if (tour.role.split('|').contains('COUNTRY_LEADER')) {
          expect(tour, same(Tours.leader));
        }
      }
    });
  });

  group('help topics', () {
    test('the five problems the runbook answers are the five on the screen', () {
      expect(HelpTopics.all.length, 5);
      expect(
        HelpTopics.all.map((HelpTopic t) => t.titleKey).toList(),
        <String>[
          'helpCannotSignInTitle',
          'helpNoNetworkTitle',
          'helpDuplicateTitle',
          'helpWrongUnitTitle',
          'helpDeleteDataTitle',
        ],
      );
    });

    test('every topic has a title and a body in six languages', () {
      final Set<String> keys = <String>{
        ...HelpTopics.keys,
        for (final RoleTour t in Tours.all)
          for (final TourStep s in t.steps) ...<String>[s.titleKey, s.bodyKey],
        'helpAndSupport',
        'helpIntro',
        'helpWhatsAppButton',
        'helpWhatsAppWhy',
        'helpNoHelpdesk',
        'helpCallButton',
        'helpCopiedNumber',
        'helpCommonProblems',
        'helpRetakeTour',
        'tourSkip',
        'tourNext',
        'tourDone',
        'tourShowMe',
        'back',
      };
      for (final String key in keys) {
        expect(Strings.values.containsKey(key), isTrue, reason: '$key missing');
        for (final GoYeLanguage language in GoYeLanguage.values) {
          expect(
            Strings.values[key]![language],
            isNotNull,
            reason: '$key has no ${language.tag}',
          );
          expect(Strings.values[key]![language]!.trim(), isNotEmpty);
        }
      }
    });

    test('no help or tour sentence is left in English in all three languages',
        () {
      // The i18n check flags this repo-wide; this narrows it to Phase 7, where
      // a half-translated support screen is worse than an English one.
      for (final String key in <String>[
        ...HelpTopics.keys,
        for (final RoleTour t in Tours.all)
          for (final TourStep s in t.steps) s.bodyKey,
      ]) {
        final Map<GoYeLanguage, String> v = Strings.values[key]!;
        final bool englishEverywhere =
            v[GoYeLanguage.yo] == v[GoYeLanguage.en] &&
                v[GoYeLanguage.ha] == v[GoYeLanguage.en] &&
                v[GoYeLanguage.ig] == v[GoYeLanguage.en];
        expect(
          englishEverywhere,
          isFalse,
          reason: '$key is English in yo/ha/ig — untranslated',
        );
      }
    });
  });

  group('helpdesk contact', () {
    test('digit-normalises the number for wa.me', () {
      const HelpdeskContact c = HelpdeskContact(
        whatsApp: '+234 801 234 5678',
        phone: '+234 801 234 5678',
      );
      expect(c.whatsAppUri.toString(), startsWith('https://wa.me/2348012345678'));
      expect(c.dialUri.toString(), startsWith('tel:'));
      expect(c.isConfigured, isTrue);
    });

    test('a build with no number has no links and says so', () {
      const HelpdeskContact none = HelpdeskContact();
      expect(none.whatsAppUri, isNull);
      expect(none.dialUri, isNull);
      expect(none.isConfigured, isFalse);
      expect(none.displayText, isEmpty);
    });

    test('the prefilled message names the app so support knows the context', () {
      const HelpdeskContact c = HelpdeskContact(whatsApp: '2348012345678');
      expect(c.whatsAppUri!.queryParameters['text'], contains('Go-Ye'));
    });

    test('opening is attempted through the injectable launcher', () async {
      // No OS call in a test: the launcher is the seam, and a fake proves the
      // button's path without opening a browser on the runner.
      final List<Uri> calls = <Uri>[];
      HelpdeskContact.launcher = (Uri uri) async {
        calls.add(uri);
        return true;
      };
      const HelpdeskContact c = HelpdeskContact(
        whatsApp: '2348012345678',
        phone: '08012345678',
      );
      expect(await c.openWhatsApp(), isTrue);
      expect(await c.openDialler(), isTrue);
      expect(calls, hasLength(2));
      expect(calls.first.host, 'wa.me');
      expect(calls.last.scheme, 'tel');
    });

    test('a failed launch is reported, never swallowed as success', () async {
      HelpdeskContact.launcher = (Uri uri) async => false;
      const HelpdeskContact c = HelpdeskContact(whatsApp: '2348012345678');
      expect(await c.openWhatsApp(), isFalse);
    });
  });
}

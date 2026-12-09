
/// One step in a role's first-launch tour.
///
/// Content, not widgets: a tour step is three sentences and a route, so it can
/// be checked for completeness in a plain test — every role has a tour, every
/// step names a screen that exists, and every string is translated — without a
/// rendering engine. Phase 5's lesson was that a widget-only test proves the
/// widget builds, not that it says anything true.
class TourStep {
  const TourStep({
    required this.titleKey,
    required this.bodyKey,
    required this.route,
    this.iconName,
  });

  /// Localisation keys, resolved through [Strings], so the tour speaks the
  /// reader's language rather than the developer's.
  final String titleKey;
  final String bodyKey;

  /// Where "Show me" takes the user. Must be one of `GoYeRoutes` — a test
  /// asserts it, because a tour that navigates to a 404 is worse than no tour.
  final String route;

  /// Icon hint for the tour card. Kept as a name so this file has no Flutter
  /// dependency and stays trivially testable.
  final String? iconName;
}

/// A role's tour, in order.
class RoleTour {
  const RoleTour({required this.role, required this.steps});

  /// The API role this tour is for (`ADMIN`, `PARISH_PASTOR_ADMIN`, …).
  final String role;
  final List<TourStep> steps;
}

/// The tours, one per role the product actually ships.
///
/// Deliberately written for the *job*, not the screen: a parish pastor is shown
/// "who is on your list", not "Converts screen, filter bar, sort order". The
/// first step of every tour is "add a convert", because that is the action the
/// whole product exists for and the one a new leader is asked about first.
abstract final class Tours {
  /// Admin is a different product: no unit, a country-by-country drill-down, and
  /// the outbound-message budget. Its tour says so instead of pretending the
  /// dashboard is the same one a parish sees.
  static const RoleTour admin = RoleTour(
    role: 'ADMIN',
    steps: <TourStep>[
      TourStep(
        titleKey: 'tourAdminTotalsTitle',
        bodyKey: 'tourAdminTotalsBody',
        route: '/dashboard',
        iconName: 'dashboard',
      ),
      TourStep(
        titleKey: 'tourAdminReportTitle',
        bodyKey: 'tourAdminReportBody',
        route: '/admin/kpi',
        iconName: 'insights',
      ),
      TourStep(
        titleKey: 'tourAdminCountryTitle',
        bodyKey: 'tourAdminCountryBody',
        route: '/dashboard',
        iconName: 'public',
      ),
      TourStep(
        titleKey: 'tourAdminUnitsTitle',
        bodyKey: 'tourAdminUnitsBody',
        route: '/units',
        iconName: 'account_tree',
      ),
      TourStep(
        titleKey: 'tourAdminMessagesTitle',
        bodyKey: 'tourAdminMessagesBody',
        route: '/admin/messages',
        iconName: 'sms',
      ),
      // Phase 8.3. The inbox is where the feedback button's output is dealt
      // with, so a tour that mentions neither leaves a new Admin with a button
      // nobody reads.
      TourStep(
        titleKey: 'tourAdminFeedbackTitle',
        bodyKey: 'tourAdminFeedbackBody',
        route: '/admin/feedback',
        iconName: 'inbox',
      ),
    ],
  );

  /// Country, region, province, zone and area leaders see the same screens; only
  /// the word for "under me" changes, and the tour says the shape once rather
  /// than five times. `{level}` is substituted with the leader's own level.
  static const RoleTour leader = RoleTour(
    role: 'COUNTRY_LEADER',
    steps: <TourStep>[
      TourStep(
        titleKey: 'tourLeaderScopeTitle',
        bodyKey: 'tourLeaderScopeBody',
        route: '/dashboard',
        iconName: 'dashboard',
      ),
      TourStep(
        titleKey: 'tourLeaderAddConvertTitle',
        bodyKey: 'tourLeaderAddConvertBody',
        route: '/converts',
        iconName: 'volunteer_activism',
      ),
      TourStep(
        titleKey: 'tourLeaderDrillDownTitle',
        bodyKey: 'tourLeaderDrillDownBody',
        route: '/dashboard',
        iconName: 'insights',
      ),
      TourStep(
        titleKey: 'tourLeaderFollowupTitle',
        bodyKey: 'tourLeaderFollowupBody',
        route: '/followup',
        iconName: 'checklist',
      ),
    ],
  );

  /// The parish runs the field work: converts, members, follow-up and the
  /// promotion of a planted convert. It has no level beneath it, so no units.
  static const RoleTour parish = RoleTour(
    role: 'PARISH_PASTOR_ADMIN',
    steps: <TourStep>[
      TourStep(
        titleKey: 'tourParishAddConvertTitle',
        bodyKey: 'tourParishAddConvertBody',
        route: '/converts',
        iconName: 'volunteer_activism',
      ),
      TourStep(
        titleKey: 'tourParishFollowupTitle',
        bodyKey: 'tourParishFollowupBody',
        route: '/followup',
        iconName: 'checklist',
      ),
      TourStep(
        titleKey: 'tourParishMembersTitle',
        bodyKey: 'tourParishMembersBody',
        route: '/members',
        iconName: 'groups',
      ),
      TourStep(
        titleKey: 'tourParishOfflineTitle',
        bodyKey: 'tourParishOfflineBody',
        route: '/converts',
        iconName: 'cloud_off',
      ),
    ],
  );

  /// A soul-winner and a follow-up worker use two screens between them and are
  /// on other people's phones and slow networks. Their tour is two steps long on
  /// purpose.
  static const RoleTour worker = RoleTour(
    role: 'SOUL_WINNER|FOLLOWUP_WORKER',
    steps: <TourStep>[
      TourStep(
        titleKey: 'tourWorkerAddTitle',
        bodyKey: 'tourWorkerAddBody',
        route: '/converts',
        iconName: 'volunteer_activism',
      ),
      TourStep(
        titleKey: 'tourWorkerTodayTitle',
        bodyKey: 'tourWorkerTodayBody',
        route: '/followup',
        iconName: 'checklist',
      ),
    ],
  );

  static const List<RoleTour> all = <RoleTour>[admin, leader, parish, worker];

  /// The tour for [role], or null when the role has none (a role added to the
  /// API before the app is updated should get no tour, not the wrong one).
  ///
  /// `role` on a [RoleTour] is a plain API role or an `A|B` list of them — never
  /// a pattern. It held `*_LEADER` for three commits, which no `==` or `split`
  /// can match, so the five leader levels silently got no tour at all while the
  /// tour test passed (it asserted the suffix rule in the code below, not the
  /// field). A role that is not named by a tour gets the suffix rule, and a role
  /// the suffix rule also misses gets nothing.
  static RoleTour? forRole(String? role) {
    if (role == null || role.isEmpty) return null;
    for (final RoleTour tour in all) {
      for (final String named in tour.role.split('|')) {
        if (named == role) return tour;
      }
    }
    // Country/region/province/zone/area all end in `_LEADER`. A future role
    // named, say, `ASSISTANT_LEADER` would land here too, which is the right
    // default: the leader tour is about the hierarchy, and every leader level
    // has the same one.
    if (role.endsWith('_LEADER')) return leader;
    return null;
  }
}

/// The help topics on the Help & Support screen.
///
/// The same five questions the runbook answers (`docs/training/HELPDESK.md`),
/// because a user who reads the app and a support volunteer who reads the
/// runbook should be looking at the same answers.
class HelpTopic {
  const HelpTopic({required this.titleKey, required this.bodyKey});

  final String titleKey;
  final String bodyKey;
}

abstract final class HelpTopics {
  static const List<HelpTopic> all = <HelpTopic>[
    HelpTopic(titleKey: 'helpCannotSignInTitle', bodyKey: 'helpCannotSignInBody'),
    HelpTopic(titleKey: 'helpNoNetworkTitle', bodyKey: 'helpNoNetworkBody'),
    HelpTopic(titleKey: 'helpDuplicateTitle', bodyKey: 'helpDuplicateBody'),
    HelpTopic(titleKey: 'helpWrongUnitTitle', bodyKey: 'helpWrongUnitBody'),
    HelpTopic(titleKey: 'helpDeleteDataTitle', bodyKey: 'helpDeleteDataBody'),
  ];

  /// Every key the help screen reads. Used by a test to prove the catalogue has
  /// them all in six languages before the screen is ever built.
  static List<String> get keys => <String>[
        for (final HelpTopic t in all) ...<String>[t.titleKey, t.bodyKey],
      ];
}

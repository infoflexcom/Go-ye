import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../common/language.dart';
import '../data/session.dart';
import '../features/admin/kpi_report_screen.dart';
import '../features/feedback/feedback_inbox_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/feedback/feedback_screen.dart';
import '../features/admin/messages_screen.dart';
import '../features/auth/change_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/converts/converts_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/followup/followup_screen.dart';
import '../features/help/help_content.dart';
import '../features/help/help_screen.dart';
import '../features/help/tour_screen.dart';
import '../features/help/tour_seen.dart';
import '../features/members/members_screen.dart';
import '../features/tracts/tracts_screen.dart';
import '../features/units/units_screen.dart';
import '../features/splash/splash_screen.dart';
import '../features/shell/app_shell.dart';
import '../theme/app_theme.dart';

/// Route names and paths in one place: navigation never uses a raw string at a
/// call site, so a rename is a compile error rather than a 404 screen.
abstract final class GoYeRoutes {
  static const String splash = 'splash';
  static const String splashPath = '/';

  static const String login = 'login';
  static const String loginPath = '/login';

  /// The one screen a session with an operator-issued password may reach.
  static const String changePassword = 'change-password';
  static const String changePasswordPath = '/change-password';

  static const String dashboard = 'dashboard';
  static const String dashboardPath = '/dashboard';

  static const String converts = 'converts';
  static const String convertsPath = '/converts';

  static const String members = 'members';
  static const String membersPath = '/members';

  static const String followup = 'followup';
  static const String followupPath = '/followup';

  static const String units = 'units';
  static const String unitsPath = '/units';

  static const String tracts = 'tracts';
  static const String tractsPath = '/tracts';

  static const String messages = 'messages';
  static const String messagesPath = '/admin/messages';

  /// Phase 8.3 — tell the office about a problem, and see the reply.
  ///
  /// Not Admin-only: every signed-in user may send feedback, which is the point
  /// of a feedback button.
  static const String feedback = 'feedback';
  static const String feedbackPath = '/feedback';

  /// Phase 8.3 — the feature-request log. Readable and votable by everyone.
  static const String featureRequests = 'feature-requests';
  static const String featureRequestsPath = '/feature-requests';

  /// Phase 8.3 — the Admin inbox. Admin-only, like the other consoles.
  static const String feedbackInbox = 'feedback-inbox';
  static const String feedbackInboxPath = '/admin/feedback';

  /// The in-app notifications inbox. Every signed-in role has one.
  static const String notifications = 'notifications';
  static const String notificationsPath = '/notifications';

  /// Phase 8.1 — the Directorate's quarterly and annual report.
  static const String kpiReport = 'kpi-report';
  static const String kpiReportPath = '/admin/kpi';

  /// Phase 7.1 — the first-launch tour and the Help & Support screen.
  static const String tour = 'tour';
  static const String tourPath = '/tour';

  static const String help = 'help';
  static const String helpPath = '/help';
}

/// One bottom-bar / sidebar entry.
@immutable
class GoYeDestination {
  const GoYeDestination({
    required this.path,
    required this.icon,
    required this.selectedIcon,
    required this.key,
    this.primary = false,
  });

  final String path;
  final IconData icon;
  final IconData selectedIcon;

  /// Localisation key read through [Strings].
  final String key;

  /// Shown on the phone bottom bar. The rest live behind "More": six labelled
  /// bar items do not fit a 360 dp phone without truncating every word, and a
  /// truncated label is worse than one extra tap.
  final bool primary;

  String label(Strings strings) => strings.get(key);
}

/// Destinations available to this session.
///
/// Admin gets the global drill-down; a unit leader gets their level's view.
/// Modules that a role cannot use (Admin has no unit, so no "my unit" table)
/// are absent rather than disabled: a greyed-out button is a support call.
List<GoYeDestination> goYeDestinations(SessionState session) {
  return <GoYeDestination>[
    const GoYeDestination(
      path: GoYeRoutes.dashboardPath,
      icon: Icons.space_dashboard_outlined,
      selectedIcon: Icons.space_dashboard,
      key: 'dashboard',
      primary: true,
    ),
    // The hierarchy screen exists for Admin and for any leader who has a legal
    // level beneath them; a parish has none, so it is not offered.
    if (session.isAdmin || session.creatableChildLevel != null)
      const GoYeDestination(
        path: GoYeRoutes.unitsPath,
        icon: Icons.account_tree_outlined,
        selectedIcon: Icons.account_tree,
        key: 'units',
      ),
    const GoYeDestination(
      path: GoYeRoutes.convertsPath,
      icon: Icons.volunteer_activism_outlined,
      selectedIcon: Icons.volunteer_activism,
      key: 'converts',
      primary: true,
    ),
    const GoYeDestination(
      path: GoYeRoutes.membersPath,
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups,
      key: 'members',
      primary: true,
    ),
    const GoYeDestination(
      path: GoYeRoutes.followupPath,
      icon: Icons.checklist_outlined,
      selectedIcon: Icons.checklist,
      key: 'today',
      primary: true,
    ),
    const GoYeDestination(
      path: GoYeRoutes.tractsPath,
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book,
      key: 'tracts',
    ),
    // Outbound message spend is HQ business: the screen is Admin-only and the
    // API rejects it for everyone else, so hiding it is courtesy, not security.
    if (session.isAdmin)
      const GoYeDestination(
        path: GoYeRoutes.messagesPath,
        icon: Icons.sms_outlined,
        selectedIcon: Icons.sms,
        key: 'messages',
      ),
    // Phase 8.3. Both of these are for every role: anyone may report a problem
    // or suggest an idea, and the log is only useful if everyone can see it.
    // They are not `primary`, so they sit in "More" rather than taking a
    // bottom-bar slot from the daily work.
    const GoYeDestination(
      path: GoYeRoutes.feedbackPath,
      icon: Icons.feedback_outlined,
      selectedIcon: Icons.feedback,
      key: 'feedback',
    ),
    const GoYeDestination(
      path: GoYeRoutes.featureRequestsPath,
      icon: Icons.lightbulb_outline,
      selectedIcon: Icons.lightbulb,
      key: 'featureRequests',
    ),
    // Everyone who is signed in has an inbox: reassignments land here.
    const GoYeDestination(
      path: GoYeRoutes.notificationsPath,
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications,
      key: 'notificationsTitle',
    ),
    // The inbox shows everything everyone sent, so it is Admin's.
    if (session.isAdmin)
      const GoYeDestination(
        path: GoYeRoutes.feedbackInboxPath,
        icon: Icons.inbox_outlined,
        selectedIcon: Icons.inbox,
        // `messageInbox` is the catalogue key for "Feedback inbox". The first
        // version used `feedbackInbox`, which is not a key: Strings.raw() falls
        // back to the key itself, so an Admin's sidebar item read literally
        // "feedbackInbox". Caught by check_i18n once it learned to read these.
        key: 'messageInbox',
      ),
    // Phase 8.1, widened: Admin reads the global/country report; everyone
    // attached to a unit reads their own unit-and-below report from the same
    // screen. The API pins the scope server-side, so offering the destination
    // to unit members is safe — hiding it was the only thing stopping them.
    if (session.isAdmin || session.user?.orgUnitId != null)
      const GoYeDestination(
        path: GoYeRoutes.kpiReportPath,
        icon: Icons.insights_outlined,
        selectedIcon: Icons.insights,
        key: 'kpiReport',
      ),
  ];
}

final Provider<GoRouter> appRouterProvider = Provider<GoRouter>((Ref ref) {
  final GoRouter router = GoRouter(
    initialLocation: GoYeRoutes.splashPath,
    debugLogDiagnostics: false,
    refreshListenable: _SessionRefresh(ref),
    redirect: (BuildContext context, GoRouterState state) {
      final SessionState session = ref.read(sessionProvider);
      final String location = state.matchedLocation;
      final bool atSplash = location == GoYeRoutes.splashPath;
      final bool atLogin = location == GoYeRoutes.loginPath;

      switch (session.status) {
        case AuthStatus.restoring:
          // Stay on the splash: reading the saved token is fast, and flashing
          // the login screen first is what makes an app feel broken.
          return atSplash ? null : GoYeRoutes.splashPath;
        case AuthStatus.signedOut:
          return atLogin ? null : GoYeRoutes.loginPath;
        case AuthStatus.mustChangePassword:
          // Everything is redirected here, including the splash: the account
          // cannot use any other screen, and the API would refuse it anyway with
          // a 403 the shell would render as an empty page.
          final bool atChange = location == GoYeRoutes.changePasswordPath;
          return atChange ? null : GoYeRoutes.changePasswordPath;
        case AuthStatus.signedIn:
          // Phase 7.1: a role that has a tour sees it once, before the dashboard.
          // This has to be decided *first*, including for the splash and login
          // locations: GoRouter ignores a redirect whose target is the location
          // it is already on, so `splash -> /dashboard` followed by a second
          // redirect to `/tour` bounces back to /dashboard and the tour never
          // shows. The tour is also exempt from the other redirects — its own
          // "skip" and the help screen's "retake" depend on it, and redirecting
          // away from /tour would make the tour impossible to finish.
          final bool onHelpArea = location == GoYeRoutes.tourPath ||
              location == GoYeRoutes.helpPath;
          if (onHelpArea) return null;
          final TourSeenController tour = ref.read(tourSeenProvider.notifier);
          if (tour.shouldOfferTour &&
              Tours.forRole(session.user?.role) != null) {
            return GoYeRoutes.tourPath;
          }
          if (atSplash || atLogin || location == GoYeRoutes.changePasswordPath) {
            return GoYeRoutes.dashboardPath;
          }
          return null;
      }
    },
    routes: <RouteBase>[
      GoRoute(
        name: GoYeRoutes.splash,
        path: GoYeRoutes.splashPath,
        builder: (BuildContext context, GoRouterState state) =>
            const SplashScreen(),
      ),
      GoRoute(
        name: GoYeRoutes.login,
        path: GoYeRoutes.loginPath,
        builder: (BuildContext context, GoRouterState state) =>
            const LoginScreen(),
      ),
      GoRoute(
        name: GoYeRoutes.changePassword,
        path: GoYeRoutes.changePasswordPath,
        builder: (BuildContext context, GoRouterState state) =>
            const ChangePasswordScreen(),
      ),
      // Phase 7.1 — top level, not inside the ShellRoute. Both are full-screen
      // takeovers: the tour is what a brand-new user sees *before* there is any
      // navigation to show, and the help screen is reachable when the tour has
      // not been finished. Registered inside the shell they mounted a sidebar
      // with no selected destination, behind content that covers it.
          GoRoute(
            name: GoYeRoutes.tour,
            path: GoYeRoutes.tourPath,
            builder: (BuildContext context, GoRouterState state) =>
                const TourScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.help,
            path: GoYeRoutes.helpPath,
            builder: (BuildContext context, GoRouterState state) =>
                const HelpScreen(),
          ),
      ShellRoute(
        builder: (BuildContext context, GoRouterState state, Widget child) =>
            AppShell(location: state.matchedLocation, child: child),
        routes: <RouteBase>[
          GoRoute(
            name: GoYeRoutes.dashboard,
            path: GoYeRoutes.dashboardPath,
            builder: (BuildContext context, GoRouterState state) =>
                const DashboardScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.units,
            path: GoYeRoutes.unitsPath,
            builder: (BuildContext context, GoRouterState state) =>
                const UnitsScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.converts,
            path: GoYeRoutes.convertsPath,
            builder: (BuildContext context, GoRouterState state) =>
                const ConvertsScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.members,
            path: GoYeRoutes.membersPath,
            builder: (BuildContext context, GoRouterState state) =>
                const MembersScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.followup,
            path: GoYeRoutes.followupPath,
            builder: (BuildContext context, GoRouterState state) =>
                const FollowupScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.tracts,
            path: GoYeRoutes.tractsPath,
            builder: (BuildContext context, GoRouterState state) =>
                const TractsScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.kpiReport,
            path: GoYeRoutes.kpiReportPath,
            builder: (BuildContext context, GoRouterState state) =>
                const KpiReportScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.feedback,
            path: GoYeRoutes.feedbackPath,
            builder: (BuildContext context, GoRouterState state) =>
                const FeedbackScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.featureRequests,
            path: GoYeRoutes.featureRequestsPath,
            builder: (BuildContext context, GoRouterState state) =>
                const FeatureRequestsScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.notifications,
            path: GoYeRoutes.notificationsPath,
            builder: (BuildContext context, GoRouterState state) =>
                const NotificationsScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.feedbackInbox,
            path: GoYeRoutes.feedbackInboxPath,
            builder: (BuildContext context, GoRouterState state) =>
                const FeedbackInboxScreen(),
          ),
          GoRoute(
            name: GoYeRoutes.messages,
            path: GoYeRoutes.messagesPath,
            builder: (BuildContext context, GoRouterState state) =>
                const MessagesScreen(),
          ),
        ],
      ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) => Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(Icons.explore_off_outlined, size: 44, color: GoYeColors.red),
              const SizedBox(height: 12),
              Text(
                context.strings.get('notFound'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go(GoYeRoutes.dashboardPath),
                child: Text(context.strings.get('backToDashboard')),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Bridges Riverpod state to go_router's `refreshListenable`, so a sign-out
/// while on a protected route immediately lands on the login screen.
class _SessionRefresh extends ChangeNotifier {
  _SessionRefresh(Ref ref) {
    _subscription = ref.listen<SessionState>(
      sessionProvider,
      (SessionState? previous, SessionState next) {
        if (previous?.status != next.status) notifyListeners();
      },
    );
  }

  late final ProviderSubscription<SessionState> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

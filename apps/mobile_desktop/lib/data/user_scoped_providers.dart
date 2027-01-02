import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/admin/messages_repository.dart';
import '../features/converts/converts_repository.dart';
import '../features/dashboard/drilldown_screen.dart';
import '../features/feedback/feedback_repository.dart';
import '../features/followup/followup_repository.dart';
import '../features/members/members_repository.dart';
import '../features/tracts/tracts_repository.dart';
import '../features/units/units_screen.dart';
import 'dashboard_repository.dart';
import 'kpi_repository.dart';
import 'session.dart';

/// Forgets every server-fetched value that belongs to one person's scope.
///
/// Riverpod keeps a `FutureProvider`'s result for the life of the app process,
/// and nothing else in the app clears it. Without this, a leader who signs out
/// and a different leader who signs in on the same machine would see the first
/// person's dashboard, levels-below and lists until something refetched — the
/// wrong-scope figures a leader must never be shown.
///
/// Called whenever the signed-in user changes (sign-in, sign-out, switch).
void forgetUserScopedData(Ref ref) {
  ref
    ..invalidate(myDashboardProvider)
    ..invalidate(unitChildrenProvider)
    ..invalidate(unitDescendantsProvider)
    ..invalidate(unitDashboardProvider)
    ..invalidate(unitsProvider)
    ..invalidate(convertsProvider)
    ..invalidate(membersProvider)
    ..invalidate(tasksProvider)
    ..invalidate(followupSummaryProvider)
    ..invalidate(tractsProvider)
    ..invalidate(allTractsProvider)
    ..invalidate(tractAnalyticsProvider)
    ..invalidate(myFeedbackProvider)
    ..invalidate(adminInboxProvider)
    ..invalidate(featureRequestsProvider)
    ..invalidate(messageUsageProvider)
    ..invalidate(kpiReportProvider);
}

/// Keeps the app's user-scoped data in step with the signed-in person.
///
/// Read once by the root widget so the listener lives for the whole app. A
/// token refresh keeps the same user id, so it clears nothing.
final Provider<void> userScopeWatcherProvider = Provider<void>((Ref ref) {
  ref.listen<SessionState>(sessionProvider, (
    SessionState? previous,
    SessionState next,
  ) {
    if (previous?.user?.id != next.user?.id) {
      forgetUserScopedData(ref);
    }
  });
});

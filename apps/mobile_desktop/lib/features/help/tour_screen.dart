import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_strings.dart';
import '../../common/language.dart';
import '../../data/session.dart';
import '../../router/app_router.dart';
import '../../theme/app_theme.dart';
import 'help_content.dart';
import 'tour_seen.dart';

/// The first-launch tour, one role at a time.
///
/// Shown as a route rather than an overlay on the dashboard so that losing the
/// tour (a phone call, a dead battery) is recoverable: the dashboard's help
/// button navigates back here. An overlay that vanishes with the widget tree
/// would leave someone half-taught with no way back.
///
/// "Show me" navigates to the screen the step describes and marks the tour seen:
/// the user has left the tour to do the thing, which is the point.
class TourScreen extends ConsumerStatefulWidget {
  const TourScreen({super.key});

  static const Key nextKey = Key('tour-next');
  static const Key backKey = Key('tour-back');
  static const Key skipKey = Key('tour-skip');
  static const Key showMeKey = Key('tour-show-me');
  static const Key doneKey = Key('tour-done');

  @override
  ConsumerState<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends ConsumerState<TourScreen> {
  int _index = 0;

  /// Per-role tours differ in length, so the index is clamped rather than
  /// trusted: a role change (a promotion, a re-issued token) while the tour is
  /// open could otherwise index past the end.
  List<TourStep> _stepsFor(SessionState session) {
    final RoleTour? tour = Tours.forRole(session.user?.role);
    return tour?.steps ?? const <TourStep>[];
  }

  Future<void> _finish() async {
    // The router is captured before the await: `context.go` afterwards is a
    // BuildContext use across an async gap, which the analysis treats as an
    // error even behind `mounted`.
    final GoRouter router = GoRouter.of(context);
    await ref.read(tourSeenProvider.notifier).markSeen();
    router.go(GoYeRoutes.dashboardPath);
  }

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final Strings strings = ref.watch(stringsProvider);
    final List<TourStep> steps = _stepsFor(session);

    // A role with no tour goes straight to the dashboard: an empty tour is not
    // worth a screen, and a crash here would strand a new user on launch.
    if (steps.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(GoYeRoutes.dashboardPath);
      });
      return const Scaffold(body: SizedBox.shrink());
    }

    final int index = _index.clamp(0, steps.length - 1);
    final TourStep step = steps[index];
    final bool last = index == steps.length - 1;

    return Scaffold(
      backgroundColor: GoYeColors.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Image.asset(
                        'assets/images/app_logo.png',
                        width: 36,
                        height: 36,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          GoYeStrings.appName,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      TextButton(
                        key: TourScreen.skipKey,
                        onPressed: _finish,
                        child: Text(strings.get('tourSkip')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _StepDots(count: steps.length, index: index),
                  const SizedBox(height: 20),
                  Text(
                    strings.get(step.titleKey),
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    strings.get(step.bodyKey),
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          height: 1.45,
                          color: GoYeColors.textMuted,
                        ),
                  ),
                  const SizedBox(height: 28),
                  FilledButton.icon(
                    key: TourScreen.showMeKey,
                    onPressed: () async {
                      // `context.go` after an await trips
                      // use_build_context_synchronously even behind `mounted`:
                      // the router is captured first, and *it* is what is used
                      // afterwards. A router outlives the await; the widget may
                      // not.
                      final GoRouter router = GoRouter.of(context);
                      await ref.read(tourSeenProvider.notifier).markSeen();
                      router.go(step.route);
                    },
                    icon: const Icon(Icons.arrow_forward),
                    label: Text(strings.get('tourShowMe')),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      if (index > 0)
                        OutlinedButton(
                          key: TourScreen.backKey,
                          onPressed: () => setState(() => _index = index - 1),
                          child: Text(strings.get('back')),
                        ),
                      const Spacer(),
                      if (last)
                        TextButton(
                          key: TourScreen.doneKey,
                          onPressed: _finish,
                          child: Text(strings.get('tourDone')),
                        )
                      else
                        TextButton(
                          key: TourScreen.nextKey,
                          onPressed: () => setState(() => _index = index + 1),
                          child: Text(strings.get('tourNext')),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "2 of 4" as dots. A progress bar would imply work being completed; this is
/// just where you are.
class _StepDots extends StatelessWidget {
  const _StepDots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        for (int i = 0; i < count; i++)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Container(
              width: i == index ? 24 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == index ? GoYeColors.green : GoYeColors.surfaceAlt,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    );
  }
}

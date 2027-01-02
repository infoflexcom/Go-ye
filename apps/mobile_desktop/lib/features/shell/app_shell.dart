import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_strings.dart';
import '../../common/language.dart';
import '../../data/session.dart';
import '../../data/update_check.dart';
import '../../router/app_router.dart';
import '../../theme/app_theme.dart';
import '../../common/sign_out.dart';
import '../notifications/device_registration.dart';
import '../notifications/notifications_repository.dart';
import 'sync_badge.dart';

/// The signed-in frame: bottom navigation on phones (one-hand reach), a
/// persistent sidebar on Windows/tablet (mouse + keyboard, sortable tables).
///
/// Both are the same [AppShell] and the same [GoYeDestination] list, so a
/// feature can never appear on one platform and be missing on another.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child, required this.location});

  static const Key bottomBarKey = Key('shell-bottom-bar');
  static const Key sideBarKey = Key('shell-side-bar');

  final Widget child;

  /// Current route, so the shell can highlight the active destination.
  final String location;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SessionState session = ref.watch(sessionProvider);
    // Registers this install for push once signed in. Without a push token it does
    // nothing, and the in-app inbox still works. Errors are not shown here.
    ref.watch(deviceRegistrationProvider);
    // Unread notifications: shown on More, on the notifications entry, and on the
    // dashboard bell.
    final int unread = ref.watch(unreadCountProvider);
    final Strings strings = ref.watch(stringsProvider);
    final List<GoYeDestination> destinations = goYeDestinations(session);
    final bool wide = MediaQuery.sizeOf(context).width >= 900;

    final int index = _indexFor(destinations, location);
    // The bottom bar shows the four things a soul-winner does every day; the
    // rest stay one tap away in "More". Six bar entries on a 360 dp phone
    // truncate every label, which is how apps end up unusable in the field.
    final List<GoYeDestination> barDestinations = destinations
        .where((GoYeDestination d) => d.primary)
        .toList();
    final List<GoYeDestination> overflow = destinations
        .where((GoYeDestination d) => !d.primary)
        .toList();
    final bool onOverflow = index >= 0 &&
        !barDestinations.contains(destinations[index]);
    final int barIndex = onOverflow
        ? barDestinations.length
        : barDestinations.indexWhere(
            (GoYeDestination d) => d.path == (index < 0 ? '' : destinations[index].path),
          );

    // Phase 6.5: one place, every screen, both layouts. A required update is a
    // modal the user cannot dismiss, so mounting it here means no route can be
    // reached on a version the API refuses.
    const Widget update = UpdateBanner();

    if (wide) {
      return Scaffold(
        body: Row(
          children: <Widget>[
            _Sidebar(
              key: AppShell.sideBarKey,
              destinations: destinations,
              index: index,
              session: session,
              strings: strings,
            ),
            const VerticalDivider(width: 1),
            Expanded(child: Column(children: <Widget>[update, Expanded(child: child)])),
          ],
        ),
      );
    }

    return Scaffold(
      body: Column(children: <Widget>[update, Expanded(child: child)]),
      bottomNavigationBar: _BottomBar(
        key: AppShell.bottomBarKey,
        destinations: barDestinations,
        overflow: overflow.isNotEmpty,
        onOverflow: onOverflow,
        index: barIndex < 0 ? 0 : barIndex,
        strings: strings,
        unread: unread,
        onSelected: (int i) {
          if (i < barDestinations.length) {
            context.go(barDestinations[i].path);
            return;
          }
          _showMore(context, overflow, strings, unread);
        },
      ),
    );
  }

  /// The overflow sheet: every destination that did not fit the bar, with the
  /// same icons and words as the Windows sidebar.
  Future<void> _showMore(
    BuildContext context,
    List<GoYeDestination> overflow,
    Strings strings,
    int unread,
  ) {
    final bool table = Theme.of(context).platform == TargetPlatform.windows;
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: !table,
      builder: (BuildContext sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final GoYeDestination d in overflow)
              ListTile(
                leading: _badged(
                  Icon(d.icon, color: GoYeColors.navy),
                  d.path == GoYeRoutes.notificationsPath ? unread : 0,
                ),
                title: Text(d.label(strings)),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.go(d.path);
                },
              ),
            // Available on every role and every platform, including the ones
            // whose overflow is empty: help is not a module.
            ListTile(
              key: const Key('shell-help'),
              leading: const Icon(Icons.help_outline, color: GoYeColors.navy),
              title: Text(strings.get('helpAndSupport')),
              onTap: () {
                Navigator.of(sheetContext).pop();
                context.go(GoYeRoutes.helpPath);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  int _indexFor(List<GoYeDestination> destinations, String location) {
    for (int i = 0; i < destinations.length; i++) {
      if (location == destinations[i].path ||
          (destinations[i].path != GoYeRoutes.dashboardPath &&
              location.startsWith(destinations[i].path))) {
        return i;
      }
    }
    return 0;
  }
}

/// A small count on an icon, shown only when there is something to count.
Widget _badged(Widget icon, int count) =>
    count > 0 ? Badge.count(count: count, child: icon) : icon;

class _Sidebar extends ConsumerWidget {
  const _Sidebar({
    super.key,
    required this.destinations,
    required this.index,
    required this.session,
    required this.strings,
  });

  final List<GoYeDestination> destinations;
  final int index;
  final SessionState session;
  final Strings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int unread = ref.watch(unreadCountProvider);
    return Container(
      width: 250,
      color: GoYeColors.navyDark,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              child: Row(
                children: <Widget>[
                  Image.asset(
                    'assets/images/app_logo.png',
                    width: 38,
                    height: 38,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      GoYeStrings.appName,
                      style: TextStyle(
                        color: GoYeColors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18),
              child: SyncBadge(onDark: true),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: destinations.length,
                itemBuilder: (BuildContext context, int i) {
                  final GoYeDestination d = destinations[i];
                  final bool selected = i == index;
                  return InkWell(
                    onTap: () => context.go(d.path),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? GoYeColors.navyLight.withValues(alpha: 0.55)
                            : null,
                        border: Border(
                          left: BorderSide(
                            width: 4,
                            color: selected
                                ? GoYeColors.greenLight
                                : Colors.transparent,
                          ),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          _badged(
                            Icon(
                              selected ? d.selectedIcon : d.icon,
                              color: selected
                                  ? GoYeColors.white
                                  : GoYeColors.white.withValues(alpha: 0.72),
                              size: 22,
                            ),
                            d.path == GoYeRoutes.notificationsPath ? unread : 0,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              d.label(strings),
                              style: TextStyle(
                                color: selected
                                    ? GoYeColors.white
                                    : GoYeColors.white.withValues(alpha: 0.80),
                                fontSize: 15.5,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            // Phase 7.1: always the last thing before the account block, on
            // both layouts, because "where do I get help" is looked for at the
            // bottom of a navigation list.
            _HelpButton(strings: strings),
            _AccountBlock(session: session, strings: strings),
          ],
        ),
      ),
    );
  }
}

/// "Help & Support" in the Windows/tablet sidebar.
class _HelpButton extends StatelessWidget {
  const _HelpButton({required this.strings});

  final Strings strings;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: const Key('shell-help-sidebar'),
      onTap: () => context.go(GoYeRoutes.helpPath),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.help_outline,
              size: 20,
              color: GoYeColors.white.withValues(alpha: 0.78),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                strings.get('helpAndSupport'),
                style: TextStyle(
                  color: GoYeColors.white.withValues(alpha: 0.82),
                  fontSize: 14.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The phone bottom bar.
///
/// Replaces Material's `NavigationBar`, which enforces a hard **176 logical px
/// minimum per destination** — with four primary destinations plus "More" that is
/// 479 px of content, so it overflowed by 159 px on a 320 dp screen and 119 px on a
/// 360 dp one. Those are not exotic widths: 360 dp is the commonest Android phone
/// in Nigeria, and 320 dp is an iPhone SE. No label behaviour or padding tweak can
/// fix a floor that is 176 px per item.
///
/// This bar is a `Row` of `Expanded` cells, so it always fits whatever width it is
/// given. At ordinary text size it looks the same as before (icon over label). At
/// 2x text the labels go away and the icons carry a tooltip — an icon the user can
/// hit beats a label cut in half, and the destination is still named in the
/// accessibility tree, so a screen reader is unaffected.
class _BottomBar extends StatelessWidget {
  const _BottomBar({
    super.key,
    required this.destinations,
    required this.overflow,
    required this.onOverflow,
    required this.index,
    required this.strings,
    required this.unread,
    required this.onSelected,
  });

  final List<GoYeDestination> destinations;
  final bool overflow;
  final bool onOverflow;
  final int index;
  final Strings strings;

  /// Unread notifications, shown on the More item.
  final int unread;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final bool iconsOnly = textScaleOf(context) >= 1.6;
    final int count = destinations.length + (overflow ? 1 : 0);
    return Material(
      color: GoYeColors.navyDark,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: iconsOnly ? 64 : 76,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < count; i++)
                Expanded(
                  child: _BottomBarItem(
                    // `Expanded` is the whole fix: each cell takes an equal share
                    // of whatever width exists, so there is no intrinsic minimum
                    // left to overflow.
                    icon: i < destinations.length
                        ? (index == i
                            ? destinations[i].selectedIcon
                            : destinations[i].icon)
                        : (onOverflow ? Icons.more : Icons.more_horiz),
                    label: i < destinations.length
                        ? destinations[i].label(strings)
                        : strings.get('more'),
                    selected: i == index || (i >= destinations.length && onOverflow),
                    showLabel: !iconsOnly,
                    badge: i >= destinations.length ? unread : 0,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomBarItem extends StatelessWidget {
  const _BottomBarItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.showLabel,
    required this.onTap,
    this.badge = 0,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  /// A count shown on the icon; nothing is shown at zero.
  final int badge;

  @override
  Widget build(BuildContext context) {
    final Color tint =
        selected ? GoYeColors.white : GoYeColors.white.withValues(alpha: 0.70);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        onTap: onTap,
        child: Tooltip(
          message: label,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _badged(Icon(icon, color: tint, size: 24), badge),
              if (showLabel) ...<Widget>[
                const SizedBox(height: 4),
                // `softWrap: false` + ellipsis: even at 1x, a long label in a
                // narrow cell must not push the column wider than its `Expanded`.
                Text(
                  label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: tint, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountBlock extends ConsumerWidget {
  const _AccountBlock({required this.session, required this.strings});

  final SessionState session;
  final Strings strings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String role = session.user?.role ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: GoYeColors.white.withValues(alpha: 0.15)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            session.user?.name ?? '',
            style: const TextStyle(
              color: GoYeColors.white,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            role.replaceAll('_', ' '),
            style: TextStyle(
              color: GoYeColors.white.withValues(alpha: 0.70),
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 10),
          // The row needs ~200 logical px at 1x just for the icon, the dropdown's
          // chevron and the sign-out button; at 2x text the selected label alone
          // can exceed what is left. When it cannot fit, the dropdown goes full
          // width and the sign-out button moves to its own line — a layout that
          // fits beats a layout that overflows by 159 px.
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              final bool stacked = constraints.maxWidth < 210 * textScaleOf(context);
              final Widget languagePicker = DropdownButtonHideUnderline(
                  child: DropdownButton<GoYeLanguage>(
                    isDense: true,
                    dropdownColor: GoYeColors.navyDark,
                    value: ref.watch(languageProvider),
                    iconEnabledColor: Colors.white70,
                    // `isExpanded` is what makes the selected item shrink to the
                    // space it is given. Without it a DropdownButton sizes itself
                    // to its WIDEST item and overflows its `Expanded` parent — 84
                    // to 159 px at 2x text, which Phase 5.4's layout suite caught
                    // on every screen size. `isDense` only trims the padding; it
                    // does not let the content wrap.
                    isExpanded: true,
                    style: const TextStyle(
                      color: GoYeColors.white,
                      fontSize: 13,
                    ),
                    // Phase 4.5: switching language repaints every screen,
                    // because every label is read from `stringsProvider`.
                    hint: Text(strings.get('language')),
                    items: GoYeLanguage.values
                        .map(
                          (GoYeLanguage language) =>
                              DropdownMenuItem<GoYeLanguage>(
                                value: language,
                                child: Text(
                                  language.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                        )
                        .toList(),
                    onChanged: (GoYeLanguage? language) {
                      if (language != null) {
                        ref.read(languageProvider.notifier).select(language);
                      }
                    },
                  ),
                );
              final Widget signOut = IconButton(
                tooltip: strings.get('signOut'),
                onPressed: () => signOutAndReport(context, ref),
                icon: const Icon(Icons.logout, color: Colors.white70, size: 20),
              );

              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        const Icon(Icons.lock_outline,
                            size: 16, color: Colors.white70),
                        const SizedBox(width: 6),
                        Expanded(child: languagePicker),
                      ],
                    ),
                    Align(alignment: Alignment.centerRight, child: signOut),
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  const Icon(Icons.lock_outline,
                      size: 16, color: Colors.white70),
                  const SizedBox(width: 6),
                  Expanded(child: languagePicker),
                  signOut,
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// The user's text scale, defaulting to 1 when there is no MediaQuery.
///
/// Layout code needs this to decide *structure*, not just size: a row that fits at
/// 1x needs stacking at 2x, and asking the same question with the same answer is
/// how a change to one screen stops being a bug on another.
double textScaleOf(BuildContext context) =>
    MediaQuery.maybeTextScalerOf(context)?.scale(1) ?? 1.0;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_strings.dart';
import '../../common/language.dart';
import '../../data/session.dart';
import '../../router/app_router.dart';
import '../../theme/app_theme.dart';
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
    final Strings strings = ref.watch(stringsProvider);
    final List<GoYeDestination> destinations = goYeDestinations(session);
    final bool wide = MediaQuery.sizeOf(context).width >= 900;

    final int index = _indexFor(destinations, location);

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
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        key: AppShell.bottomBarKey,
        selectedIndex: index < 0 ? 0 : index,
        onDestinationSelected: (int i) => context.go(destinations[i].path),
        destinations: destinations
            .map(
              (GoYeDestination d) => NavigationDestination(
                icon: Icon(d.icon),
                selectedIcon: Icon(d.selectedIcon),
                label: d.label(strings),
              ),
            )
            .toList(),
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
                          Icon(
                            selected ? d.selectedIcon : d.icon,
                            color: selected
                                ? GoYeColors.white
                                : GoYeColors.white.withValues(alpha: 0.72),
                            size: 22,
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
            _AccountBlock(session: session, strings: strings),
          ],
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
          Row(
            children: <Widget>[
              const Icon(Icons.lock_outline, size: 16, color: Colors.white70),
              const SizedBox(width: 6),
              Expanded(
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<GoYeLanguage>(
                    isDense: true,
                    dropdownColor: GoYeColors.navyDark,
                    value: ref.watch(languageProvider),
                    iconEnabledColor: Colors.white70,
                    style: const TextStyle(
                      color: GoYeColors.white,
                      fontSize: 13,
                    ),
                    items: GoYeLanguage.values
                        .map(
                          (GoYeLanguage language) =>
                              DropdownMenuItem<GoYeLanguage>(
                                value: language,
                                child: Text(language.label),
                              ),
                        )
                        .toList(),
                    onChanged: (GoYeLanguage? language) {
                      if (language != null) {
                        ref.read(languageProvider.notifier).select(language);
                      }
                    },
                  ),
                ),
              ),
              IconButton(
                tooltip: strings.get('signOut'),
                onPressed: () => ref.read(sessionProvider.notifier).signOut(),
                icon: const Icon(Icons.logout, color: Colors.white70, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

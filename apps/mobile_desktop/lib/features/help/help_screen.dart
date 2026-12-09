import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app_strings.dart';
import '../../common/language.dart';
import '../../data/helpdesk.dart';
import '../../router/app_router.dart';
import '../../theme/app_theme.dart';
import 'help_content.dart';
import 'tour_seen.dart';

/// Help & Support: the five questions the helpdesk is actually asked, the
/// WhatsApp line, and the way back into the tour.
///
/// One screen, no search box, no categories. The runbook
/// (`docs/training/HELPDESK.md`) answers the same five questions, so a volunteer
/// reading the runbook and a pastor reading this screen give the same answer —
/// which is the only way a helpdesk stays consistent as staff change.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  static const Key whatsappKey = Key('help-whatsapp');
  static const Key retakeTourKey = Key('help-retake-tour');
  static const Key callKey = Key('help-call');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Strings strings = ref.watch(stringsProvider);
    final HelpdeskContact contact = ref.watch(helpdeskProvider);
    final bool hasWhatsApp = contact.whatsAppUri != null;

    return Scaffold(
      backgroundColor: GoYeColors.surface,
      appBar: AppBar(
        title: Text(strings.get('helpAndSupport')),
        backgroundColor: GoYeColors.navy,
        foregroundColor: GoYeColors.white,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: <Widget>[
                Text(
                  strings.get('helpIntro'),
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: GoYeColors.textMuted,
                        height: 1.4,
                      ),
                ),
                const SizedBox(height: 20),

                // The WhatsApp button is first and full width: it is the action
                // the screen exists for, and the helpdesk is on WhatsApp because
                // that is where the church already is.
                if (hasWhatsApp) ...<Widget>[
                  FilledButton.icon(
                    key: HelpScreen.whatsappKey,
                    onPressed: () => _open(context, contact, whatsApp: true),
                    icon: const Icon(Icons.chat_outlined),
                    label: Text(strings.get('helpWhatsAppButton')),
                    style: FilledButton.styleFrom(
                      backgroundColor: GoYeColors.green,
                      minimumSize: const Size.fromHeight(54),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.get('helpWhatsAppWhy'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: GoYeColors.textMuted,
                        ),
                  ),
                  const SizedBox(height: 12),
                ] else
                  // A build with no helpdesk number is a real possibility for a
                  // diocese that runs its own support. Saying so beats a button
                  // that opens WhatsApp onto an empty chat.
                  Card(
                    color: GoYeColors.surfaceAlt,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        strings.get('helpNoHelpdesk'),
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),

                if (contact.phone.trim().isNotEmpty) ...<Widget>[
                  OutlinedButton.icon(
                    key: HelpScreen.callKey,
                    onPressed: () => _open(context, contact, whatsApp: false),
                    icon: const Icon(Icons.call_outlined),
                    label: Text(
                      strings.get('helpCallButton', <String, Object?>{
                        'number': contact.phone,
                      }),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                Text(
                  strings.get('helpCommonProblems'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final HelpTopic topic in HelpTopics.all)
                  _TopicCard(
                    title: strings.get(topic.titleKey),
                    body: strings.get(topic.bodyKey),
                  ),

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),

                // Retake: the reason a tour is skippable in the first place.
                OutlinedButton.icon(
                  key: HelpScreen.retakeTourKey,
                  onPressed: () async {
                    await ref.read(tourSeenProvider.notifier).reset();
                    if (context.mounted) context.go(GoYeRoutes.tourPath);
                  },
                  icon: const Icon(Icons.replay),
                  label: Text(strings.get('helpRetakeTour')),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  '${GoYeStrings.appName} · ${GoYeStrings.version}',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: GoYeColors.textMuted,
                      ),
                ),
                Text(
                  GoYeStrings.builtBy,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: GoYeColors.textMuted,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens the helpdesk, and makes sure a failed launch is not a dead end: the
/// number is copied to the clipboard and shown, so "the button did nothing" never
/// leaves a user with no way to reach support.
Future<void> _open(
  BuildContext context,
  HelpdeskContact contact, {
  required bool whatsApp,
}) async {
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  // Read the translated string *before* the await: `context.strings` is a
  // BuildContext use, and the widget may be gone by the time the launcher
  // returns. The message is fixed either way, so resolve it now.
  final String copiedLabel = context.strings.get('helpCopiedNumber');
  final bool opened = whatsApp
      ? await contact.openWhatsApp()
      : await contact.openDialler();
  if (opened) return;
  await Clipboard.setData(ClipboardData(text: contact.displayText));
  messenger.showSnackBar(
    SnackBar(
      content: Text('$copiedLabel  ${contact.displayText}'),
      duration: const Duration(seconds: 6),
    ),
  );
}

class _TopicCard extends StatelessWidget {
  const _TopicCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      color: GoYeColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: GoYeColors.surfaceAlt),
      ),
      child: Theme(
        // The default ExpansionTile divider draws a line through the card's own
        // border; removing it is the difference between "one card" and "two
        // boxes stacked".
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              body,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    height: 1.5,
                    color: GoYeColors.textMuted,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

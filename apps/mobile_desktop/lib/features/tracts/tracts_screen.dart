import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';
import 'tract_editor_sheet.dart';
import 'tracts_repository.dart';

/// 3.6 — the tract library, with the share flow in one tap.
///
/// A tract is either text, slides or a video link. Sharing asks the API for a
/// unique link (`/t/{token}`), then hands a ready-to-paste message to the
/// clipboard: opening that link is what the analytics count.
class TractsScreen extends ConsumerStatefulWidget {
  const TractsScreen({super.key});

  static const Key listKey = Key('tracts-list');
  static const Key newTractKey = Key('tracts-new');
  static const Key analyticsKey = Key('tracts-analytics');

  @override
  ConsumerState<TractsScreen> createState() => _TractsScreenState();
}

class _TractsScreenState extends ConsumerState<TractsScreen> {
  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final String? language = ref.watch(tractLanguageProvider);
    final AsyncValue<List<TractModel>> tracts = ref.watch(
      session.isAdmin ? allTractsProvider : tractsProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tracts'),
        actions: <Widget>[
          IconButton(
            key: TractsScreen.analyticsKey,
            tooltip: 'Shares and opens',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (BuildContext context) => const AnalyticsSheet(),
            ),
            icon: const Icon(Icons.insights_outlined),
          ),
          if (session.isAdmin)
            IconButton(
              key: TractsScreen.newTractKey,
              tooltip: 'Add a tract',
              onPressed: () => showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                builder: (BuildContext context) => const TractEditorSheet(),
              ).then((bool? saved) {
                if (saved == true) ref.invalidate(allTractsProvider);
              }),
              icon: const Icon(Icons.add),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(46),
          child: SizedBox(
            height: 46,
            // Built in full rather than lazily: seven chips, and every language
            // must be reachable by drag, not only the ones that fit on first
            // paint.
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: <Widget>[
                  ChoiceChip(
                    label: const Text('All languages'),
                    selected: language == null,
                    onSelected: (_) =>
                        ref.read(tractLanguageProvider.notifier).select(null),
                  ),
                  for (final GoYeLanguage l in tractLanguages) ...<Widget>[
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: Text(l.label),
                      selected: language == l.apiCode,
                      onSelected: (_) => ref
                          .read(tractLanguageProvider.notifier)
                          .select(l.apiCode),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      body: tracts.when(
        loading: () => const LoadingState(message: 'Loading the library…'),
        error: (Object e, StackTrace _) => ErrorState(
          message: e is ApiException ? e.message : 'Could not load tracts.',
          onRetry: () => ref.invalidate(tractsProvider),
        ),
        data: (List<TractModel> rows) {
          if (rows.isEmpty) {
            return EmptyState(
              title: 'No tracts in this language yet',
              message: session.isAdmin
                  ? 'Upload the first tract: text, slides, or a video link.'
                  : 'Your Admin has not published one for this language yet.',
              icon: Icons.menu_book_outlined,
              action: session.isAdmin
                  ? FilledButton.icon(
                      onPressed: () => showModalBottomSheet<bool>(
                        context: context,
                        isScrollControlled: true,
                        builder: (BuildContext context) =>
                            const TractEditorSheet(),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Add a tract'),
                    )
                  : null,
            );
          }
          return ListView.separated(
            key: TractsScreen.listKey,
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int i) =>
                _TractCard(tract: rows[i], isAdmin: session.isAdmin),
          );
        },
      ),
    );
  }
}

class _TractCard extends ConsumerWidget {
  const _TractCard({required this.tract, required this.isAdmin});

  final TractModel tract;
  final bool isAdmin;

  Future<void> _share(BuildContext context, WidgetRef ref, String channel) async {
    try {
      final TractShareModel share = await ref
          .read(tractsRepositoryProvider)
          .share(
            tract.id,
            channel: channel,
            orgUnitId: ref.read(sessionProvider).user?.orgUnitId,
          );
      // The server builds the message and the deep link (Phase 4.1), so this
      // screen and the Windows client cannot disagree about the text a recipient
      // sees. The local fallback only runs against an older API.
      final String message = share.shareText.isNotEmpty
          ? share.shareText
          : ref
                .read(tractsRepositoryProvider)
                .shareMessage(tract, share.trackableLink);
      final ClipboardWriter clipboard = ref.read(clipboardWriterProvider);
      await clipboard.write(message);
      if (context.mounted) {
        // The messenger is resolved before the sheet is popped: after a pop the
        // `context` here belongs to a route that is on its way out, and a
        // SnackBar shown through it never reaches the screen.
        final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop(); // close the channel sheet
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              'Ready to paste into ${channel == 'whatsapp' ? 'WhatsApp' : 'SMS'}. '
              'The link is unique, so opens are counted.',
            ),
            action: SnackBarAction(
              label: 'Copy again',
              onPressed: () => clipboard.write(message),
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      }
    } on Exception catch (e) {
      // A share that cannot reach the clipboard must still say so: the user is
      // one paste away from sending a tract, and silence here loses that.
      if (context.mounted) {
        final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger.showSnackBar(
          SnackBar(content: Text('Could not prepare the message: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final IconData icon = switch (tract.kind) {
      'video' => Icons.play_circle_outline,
      'slides' => Icons.slideshow_outlined,
      _ => Icons.article_outlined,
    };
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE3E6EB)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, color: GoYeColors.navy),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        tract.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15.5,
                        ),
                      ),
                      Text(
                        '${tract.kind} · ${tract.language}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: GoYeColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!tract.isPublished)
                  const StatusChip(label: 'draft', color: GoYeColors.red),
              ],
            ),
            if (tract.body != null && tract.body!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  tract.body!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, height: 1.35),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                FilledButton.tonalIcon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (BuildContext context) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          ListTile(
                            leading: const Icon(
                              Icons.chat,
                              color: GoYeColors.green,
                            ),
                            title: const Text('Share to WhatsApp'),
                            onTap: () =>
                                _share(context, ref, 'whatsapp'),
                          ),
                          ListTile(
                            leading: const Icon(
                              Icons.sms_outlined,
                              color: GoYeColors.navy,
                            ),
                            title: const Text('Share by SMS'),
                            onTap: () => _share(context, ref, 'sms'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: const Text('Share'),
                ),
                const Spacer(),
                if (isAdmin)
                  TextButton.icon(
                    onPressed: () async {
                      await ref
                          .read(tractsRepositoryProvider)
                          .publish(tract.id);
                      ref.invalidate(allTractsProvider);
                    },
                    icon: Icon(
                      tract.isPublished
                          ? Icons.unpublished_outlined
                          : Icons.publish_outlined,
                      size: 18,
                    ),
                    label: Text(tract.isPublished ? 'Unpublish' : 'Publish'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Share vs open counts, per channel and per tract.
class AnalyticsSheet extends ConsumerWidget {
  const AnalyticsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<TractAnalyticsModel> analytics = ref.watch(
      tractAnalyticsProvider,
    );
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      builder: (BuildContext context, ScrollController controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.all(20),
        children: <Widget>[
          Text('Sharing that works', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'A share is a unique link; an open is somebody loading it. '
            'That is how we know which tract is reaching people.',
          ),
          const SizedBox(height: 16),
          analytics.when(
            loading: () => const SizedBox(
              height: 140,
              child: LoadingState(),
            ),
            error: (Object e, StackTrace _) => Text(
              e is ApiException ? e.message : 'Could not load analytics.',
              style: const TextStyle(color: GoYeColors.red),
            ),
            data: (TractAnalyticsModel a) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    _Big('${a.shares}', 'shares', GoYeColors.navy),
                    const SizedBox(width: 24),
                    _Big('${a.opens}', 'opens', GoYeColors.green),
                    const SizedBox(width: 24),
                    _Big('${a.openRate}%', 'open rate', GoYeColors.red),
                  ],
                ),
                const SizedBox(height: 18),
                Text('By channel', style: Theme.of(context).textTheme.titleLarge),
                for (final TractChannelStatModel c in a.byChannel)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: <Widget>[
                        Expanded(child: Text(c.channel)),
                        Text('${c.shares} shared · ${c.opens} opened'),
                      ],
                    ),
                  ),
                const SizedBox(height: 18),
                Text('By tract', style: Theme.of(context).textTheme.titleLarge),
                for (final TractStatModel t in a.byTract)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            t.title,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text('${t.shares} · ${t.opens}'),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label, this.color);

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          value,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, color: GoYeColors.textMuted),
        ),
      ],
    );
  }
}

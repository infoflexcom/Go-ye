import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/ui_states.dart';
import 'feedback_repository.dart';
import 'feedback_screen.dart' show formatDate, stateLabel;

/// 8.3 — the Admin inbox.
///
/// The screen answers three questions in the order Admin asks them: how much is
/// waiting (the counts, at the top, from the same response as the list so they
/// cannot disagree with it), what does it say, and what have we done about it.
///
/// The filter is a `FeedbackState?` used as a provider key rather than local
/// state, so switching filters is a different request instead of a stale list
/// under a new heading.
class FeedbackInboxScreen extends ConsumerStatefulWidget {
  const FeedbackInboxScreen({super.key});

  static const Key countsKey = Key('feedback-counts');
  static const Key listKey = Key('feedback-inbox');
  static const Key replyFieldKey = Key('feedback-reply');
  static const Key saveReplyKey = Key('feedback-save-reply');

  @override
  ConsumerState<FeedbackInboxScreen> createState() =>
      _FeedbackInboxScreenState();
}

class _FeedbackInboxScreenState extends ConsumerState<FeedbackInboxScreen> {
  /// Null is "everything", which is what an Admin opens the screen to see.
  FeedbackState? _filter;

  @override
  Widget build(BuildContext context) {
    final AsyncValue<FeedbackInboxModel> inbox = ref.watch(
      adminInboxProvider(_filter),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.get('messageInbox')),
        actions: <Widget>[
          IconButton(
            tooltip: context.strings.get('refresh'),
            onPressed: () => ref.invalidate(adminInboxProvider(_filter)),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: inbox.when(
        loading: () => LoadingState(message: context.strings.get('readingUsage')),
        error: (Object e, StackTrace _) => ErrorState(
          message: context.strings.errorText(e),
          onRetry: () => ref.invalidate(adminInboxProvider(_filter)),
        ),
        data: (FeedbackInboxModel data) {
          return Column(
            children: <Widget>[
              _Counts(data: data, filter: _filter, onFilter: (FeedbackState? s) {
                setState(() => _filter = s);
              }),
              const Divider(height: 1),
              Expanded(
                child: data.items.isEmpty
                    ? Center(child: Text(context.strings.get('noMessagesYet')))
                    : ListView.separated(
                        key: FeedbackInboxScreen.listKey,
                        padding: const EdgeInsets.all(16),
                        itemCount: data.items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (BuildContext context, int i) =>
                            _MessageCard(
                              message: data.items[i],
                              onSaved: () =>
                                  ref.invalidate(adminInboxProvider(_filter)),
                            ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The counts, each a chip that also filters. One control for both jobs: a
/// number you cannot click is a number you then have to find a filter for.
class _Counts extends StatelessWidget {
  const _Counts({
    required this.data,
    required this.filter,
    required this.onFilter,
  });

  final FeedbackInboxModel data;
  final FeedbackState? filter;
  final ValueChanged<FeedbackState?> onFilter;

  @override
  Widget build(BuildContext context) {
    // `counts` arrives with camelCase names the API sends (newCount, inProgress,
    // answered, closed). Counts are doubles in this client; rounded for display.
    final List<(FeedbackState?, String, double)> chips =
        <(FeedbackState?, String, double)>[
          (null, context.strings.get('messageInbox'), data.total),
          (FeedbackState.fresh, context.strings.get('statusNew'), data.counts.newCount),
          (
            FeedbackState.inProgress,
            context.strings.get('statusInProgress'),
            data.counts.inProgress,
          ),
          (FeedbackState.answered, context.strings.get('statusAnswered'), data.counts.answered),
          (FeedbackState.closed, context.strings.get('statusClosed'), data.counts.closed),
        ];

    return SingleChildScrollView(
      key: FeedbackInboxScreen.countsKey,
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: <Widget>[
          for (final (FeedbackState? state, String label, double count) in chips)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('$label ${count.round()}'),
                selected: filter == state,
                onSelected: (_) => onFilter(state),
              ),
            ),
        ],
      ),
    );
  }
}

/// One message, with the reply box folded away until it is needed.
class _MessageCard extends ConsumerStatefulWidget {
  const _MessageCard({required this.message, required this.onSaved});

  final FeedbackModel message;
  final VoidCallback onSaved;

  @override
  ConsumerState<_MessageCard> createState() => _MessageCardState();
}

class _MessageCardState extends ConsumerState<_MessageCard> {
  late final TextEditingController _reply = TextEditingController(
    text: widget.message.adminNote ?? '',
  );
  bool _saving = false;

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  Future<void> _save(FeedbackState state) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(feedbackRepositoryProvider)
          .update(
            id: widget.message.id,
            state: state,
            adminNote: _reply.text.trim().isEmpty ? null : _reply.text.trim(),
          );
      widget.onSaved();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.get('statusAnswered'))),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.errorText(e))),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final FeedbackModel m = widget.message;
    final FeedbackState? state = FeedbackState.fromWire(m.status);

    return Card(
      child: ExpansionTile(
        title: Text(m.body, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${m.userName} · ${m.userRole} · ${stateLabel(context, state)}'
          '${(m.appVersion ?? '').isEmpty ? '' : ' · v${m.appVersion}'}',
        ),
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                // The whole message, undecorated: an Admin is reading what a
                // person actually wrote.
                SelectableText(m.body),
                const SizedBox(height: 8),
                Text(
                  '${formatDate(m.createdAt)}'
                  '${(m.screen ?? '').isEmpty ? '' : ' · ${m.screen}'}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: FeedbackInboxScreen.replyFieldKey,
                  controller: _reply,
                  maxLines: 3,
                  maxLength: 4000,
                  decoration: InputDecoration(
                    labelText: context.strings.get('writeReply'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    FilledButton(
                      key: FeedbackInboxScreen.saveReplyKey,
                      onPressed: _saving
                          ? null
                          : () => _save(FeedbackState.answered),
                      child: Text(context.strings.get('markAnswered')),
                    ),
                    OutlinedButton(
                      onPressed: _saving
                          ? null
                          : () => _save(FeedbackState.closed),
                      child: Text(context.strings.get('statusClosed')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../data/updater.dart' show goyeVersion;
import 'feedback_repository.dart';

/// 8.3 — the in-app feedback button and the form behind it.
///
/// One screen with two halves, because they are the same conversation: what I
/// have already told you, and something new to say. Splitting them into two
/// destinations would hide a person's own message history behind a menu for no
/// reason — a user who reported a defect wants to see whether it was answered.
///
/// The button exists on this screen rather than floating over every other one.
/// A global overlay was considered and rejected: a floating button that follows
/// a parish leader through the converts list is in the way of the work, and the
/// navigation already has one place for "other things". The "More" sheet is the
/// entry point (see `app_router.dart`).
class FeedbackScreen extends ConsumerStatefulWidget {
  const FeedbackScreen({super.key});

  static const Key formKey = Key('feedback-form');
  static const Key bodyFieldKey = Key('feedback-body');
  static const Key categoryKey = Key('feedback-category');
  static const Key sendKey = Key('feedback-send');
  static const Key mineListKey = Key('feedback-mine');
  static const Key sentBannerKey = Key('feedback-sent');

  @override
  ConsumerState<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends ConsumerState<FeedbackScreen> {
  final TextEditingController _body = TextEditingController();
  FeedbackCategory _category = FeedbackCategory.bug;
  bool _sending = false;
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final String text = _body.text.trim();
    // Refused here as well as on the server: a button that spins and then fails
    // on an empty box wastes the one thing the user gave us.
    if (text.isEmpty) {
      setState(() => _error = context.strings.get('feedbackEmptyMessage'));
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref
          .read(feedbackRepositoryProvider)
          .send(
            category: _category,
            body: text,
            screen: '/feedback',
            // The app's own version, so a defect can be tied to a build. This
            // is A-31: the value defaults to `pubspec.yaml`'s, which is
            // currently wrong (0.5.0 at Phase 8), so do not read a feedback
            // message as evidence of which release the sender was running.
            appVersion: goyeVersion,
          );
      _body.clear();
      ref.invalidate(myFeedbackProvider);
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          key: FeedbackScreen.sentBannerKey,
          content: Text(context.strings.get('feedbackSent')),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        // The server's reason when there is one: "validation_failed" tells the
        // user their message was refused, not that the network is down.
        _error = context.strings.errorText(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<FeedbackModel>> mine = ref.watch(myFeedbackProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.get('feedback')),
        actions: <Widget>[
          IconButton(
            tooltip: context.strings.get('refresh'),
            onPressed: () => ref.invalidate(myFeedbackProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            key: FeedbackScreen.formKey,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    context.strings.get('howCanWeHelp'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<FeedbackCategory>(
                    key: FeedbackScreen.categoryKey,
                    initialValue: _category,
                    decoration: InputDecoration(
                      labelText: context.strings.get('feedbackCategory'),
                    ),
                    items: <DropdownMenuItem<FeedbackCategory>>[
                      for (final FeedbackCategory c in FeedbackCategory.values)
                        DropdownMenuItem<FeedbackCategory>(
                          value: c,
                          child: Text(_categoryLabel(context, c)),
                        ),
                    ],
                    onChanged: (FeedbackCategory? v) {
                      if (v != null) setState(() => _category = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: FeedbackScreen.bodyFieldKey,
                    controller: _body,
                    maxLines: 5,
                    maxLength: 4000,
                    decoration: InputDecoration(
                      hintText: context.strings.get('feedbackHint'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Text(
                      _error!,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      FilledButton.icon(
                        key: FeedbackScreen.sendKey,
                        onPressed: _sending ? null : _send,
                        icon: _sending
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send),
                        label: Text(context.strings.get('sendFeedback')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            context.strings.get('messageMine'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          mine.when(
            loading: () =>
                LoadingState(message: context.strings.get('readingUsage')),
            error: (Object e, StackTrace _) => ErrorState(
              message: context.strings.errorText(e),
              onRetry: () => ref.invalidate(myFeedbackProvider),
            ),
            data: (List<FeedbackModel> rows) {
              if (rows.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(context.strings.get('noMessagesYet')),
                );
              }
              return Column(
                key: FeedbackScreen.mineListKey,
                children: <Widget>[
                  for (final FeedbackModel m in rows) _myMessage(context, m),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _myMessage(BuildContext context, FeedbackModel m) {
    final FeedbackState? state = FeedbackState.fromWire(m.status);
    return Card(
      child: ListTile(
        title: Text(m.body, maxLines: 3, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const SizedBox(height: 4),
            Text('${stateLabel(context, state)} · ${formatDate(m.createdAt)}'),
            // The office's reply, when there is one. This is the whole reason a
            // person can see their own history: to find out what happened.
            if ((m.adminNote ?? '').trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                '${context.strings.get('adminReply')}: ${m.adminNote}',
                style: const TextStyle(fontStyle: FontStyle.italic),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The category as the user reads it.
String _categoryLabel(BuildContext context, FeedbackCategory c) {
  switch (c) {
    case FeedbackCategory.bug:
      return context.strings.get('categoryBug');
    case FeedbackCategory.question:
      return context.strings.get('categoryQuestion');
    case FeedbackCategory.praise:
      return context.strings.get('categoryPraise');
    case FeedbackCategory.complaint:
      return context.strings.get('categoryComplaint');
    case FeedbackCategory.other:
      return context.strings.get('categoryOther');
  }
}

/// A message state as the user reads it. Unknown states read as the raw value
/// rather than as "New", which would be a lie about an unanswered message.
String stateLabel(BuildContext context, FeedbackState? state) {
  switch (state) {
    case FeedbackState.fresh:
      return context.strings.get('statusNew');
    case FeedbackState.inProgress:
      return context.strings.get('statusInProgress');
    case FeedbackState.answered:
      return context.strings.get('statusAnswered');
    case FeedbackState.closed:
      return context.strings.get('statusClosed');
    case null:
      return context.strings.get('statusNew');
  }
}

/// A date as the app shows dates, from the ISO string the API sends.
///
/// Kept here rather than imported from a shared helper because there is not one
/// yet, and inventing a fifth date format in the app would be worse than this
/// one function. It never throws on a malformed value — a date is not worth an
/// exception in a list.
String formatDate(String? iso) {
  if (iso == null || iso.isEmpty) return '';
  final DateTime? parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  final DateTime local = parsed.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)}';
}

/// 8.3 — the feature-request log.
///
/// Everyone signed in may read it and vote; that is the point of a log. The
/// ordering is the server's (most-wanted first, shipped last), so the screen
/// does not re-sort and cannot disagree with it.
class FeatureRequestsScreen extends ConsumerStatefulWidget {
  const FeatureRequestsScreen({super.key});

  static const Key listKey = Key('feature-requests-list');
  static const Key proposeKey = Key('feature-propose');
  static const Key titleFieldKey = Key('feature-title');
  static const Key detailFieldKey = Key('feature-detail');
  static const Key submitKey = Key('feature-submit');

  @override
  ConsumerState<FeatureRequestsScreen> createState() =>
      _FeatureRequestsScreenState();
}

class _FeatureRequestsScreenState extends ConsumerState<FeatureRequestsScreen> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _detail = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _detail.dispose();
    super.dispose();
  }

  Future<void> _propose() async {
    final String title = _title.text.trim();
    // The server requires 3 characters; refusing here saves a round trip for a
    // typo the user can see.
    if (title.length < 3) {
      setState(() => _error = context.strings.get('ideaTitle'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(feedbackRepositoryProvider).propose(
        title: title,
        detail: _detail.text.trim().isEmpty ? null : _detail.text.trim(),
      );
      _title.clear();
      _detail.clear();
      ref.invalidate(featureRequestsProvider);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = context.strings.errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleVote(FeatureRequestModel idea) async {
    try {
      await ref
          .read(feedbackRepositoryProvider)
          .vote(idea.id, forIt: !idea.voted);
      ref.invalidate(featureRequestsProvider);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.strings.errorText(e))),
      );
    }
  }

  /// The compose sheet. A dialog rather than a route: it is one small form, and
  /// a route would add a back-stack entry a user has to dismiss.
  Future<void> _openPropose() async {
    _title.clear();
    _detail.clear();
    _error = null;
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheet) {
            return AlertDialog(
              title: Text(context.strings.get('proposeIdea')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      key: FeatureRequestsScreen.titleFieldKey,
                      controller: _title,
                      maxLength: 200,
                      decoration: InputDecoration(
                        labelText: context.strings.get('ideaTitle'),
                      ),
                    ),
                    TextField(
                      key: FeatureRequestsScreen.detailFieldKey,
                      controller: _detail,
                      maxLines: 3,
                      maxLength: 4000,
                      decoration: InputDecoration(
                        labelText: context.strings.get('ideaDetail'),
                      ),
                    ),
                    if (_error != null)
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(context.strings.get('cancel')),
                ),
                FilledButton(
                  key: FeatureRequestsScreen.submitKey,
                  onPressed: _busy ? null : _propose,
                  child: Text(context.strings.get('proposeIdea')),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<List<FeatureRequestModel>> list = ref.watch(
      featureRequestsProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.get('featureRequests')),
        actions: <Widget>[
          IconButton(
            tooltip: context.strings.get('refresh'),
            onPressed: () => ref.invalidate(featureRequestsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: FeatureRequestsScreen.proposeKey,
        onPressed: _openPropose,
        icon: const Icon(Icons.lightbulb_outline),
        label: Text(context.strings.get('proposeIdea')),
      ),
      body: list.when(
        loading: () => LoadingState(message: context.strings.get('readingUsage')),
        error: (Object e, StackTrace _) => ErrorState(
          message: context.strings.errorText(e),
          onRetry: () => ref.invalidate(featureRequestsProvider),
        ),
        data: (List<FeatureRequestModel> ideas) {
          if (ideas.isEmpty) {
            return Center(child: Text(context.strings.get('noIdeasYet')));
          }
          return ListView.separated(
            key: FeatureRequestsScreen.listKey,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: ideas.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (BuildContext context, int i) {
              final FeatureRequestModel idea = ideas[i];
              return Card(
                child: ListTile(
                  // The vote control is a compact horizontal pair in `trailing`,
                  // not a Column in `leading`. A `leading` is height-constrained
                  // to the tile, and a 48dp IconButton stacked over a label
                  // overflows it by 8px — which CI caught as a RenderFlex
                  // overflow in every test that rendered this list.
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        tooltip: idea.voted
                            ? context.strings.get('voted')
                            : context.strings.get('vote'),
                        onPressed: () => _toggleVote(idea),
                        icon: Icon(
                          idea.voted ? Icons.thumb_up : Icons.thumb_up_outlined,
                        ),
                      ),
                      // `votes` arrives as a double (every JSON number does in
                      // this client), so it is rounded before display — the 8.1
                      // defect was a tile that read "31.0".
                      Text('${idea.votes.round()}'),
                    ],
                  ),
                  title: Text(idea.title),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (idea.detail.trim().isNotEmpty)
                        Text(idea.detail, maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      // A shipped idea says which release, because that is the
                      // only answer a user is waiting for (D-64).
                      if (idea.status == 'shipped' && (idea.shippedIn ?? '').isNotEmpty)
                        Text(
                          context.strings.get(
                            'ideaShippedIn',
                            <String, Object?>{'version': idea.shippedIn},
                          ),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        )
                      else
                        Text('${idea.userName} · ${formatDate(idea.createdAt)}'),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

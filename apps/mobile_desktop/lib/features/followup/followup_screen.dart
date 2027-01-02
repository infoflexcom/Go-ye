import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../theme/app_theme.dart';
import 'followup_repository.dart';

/// 3.5 — the "Today" screen.
///
/// A follow-up worker opens this and sees only what they must do now: due today,
/// then what is already late. Completing a task requires an outcome note,
/// because that note is the hand-over to the next person in the ladder.
class FollowupScreen extends ConsumerStatefulWidget {
  const FollowupScreen({super.key});

  static const Key todayTabKey = Key('followup-today');
  static const Key overdueTabKey = Key('followup-overdue');
  static const Key listKey = Key('followup-list');
  static const Key mineToggleKey = Key('followup-mine');
  static const Key escalateKey = Key('followup-escalate');

  @override
  ConsumerState<FollowupScreen> createState() => _FollowupScreenState();
}

class _FollowupScreenState extends ConsumerState<FollowupScreen> {
  /// Runs the same escalation pass the BullMQ worker runs on a schedule. It is
  /// idempotent and one step per overdue task: worker > pastor > area leader,
  /// then it stops (a task nobody owns must not loop forever).
  Future<void> _escalate(BuildContext context, WidgetRef ref) async {
    try {
      final Map<String, dynamic> result = await ref
          .read(followupRepositoryProvider)
          .escalate();
      ref.invalidate(tasksProvider);
      ref.invalidate(followupSummaryProvider);
      if (context.mounted) {
        final Object? escalated =
            result['escalated'] ?? result['updated'] ?? result['count'];
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              escalated == null
                  ? context.strings.get('escalationFinished')
                  : context.strings.get(
                      'escalatedCount',
                      <String, Object?>{'count': escalated},
                    ),
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.errorText(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final TaskScope scope = ref.watch(taskScopeProvider);
    final bool mine = ref.watch(taskAssigneeProvider);
    final AsyncValue<List<TaskRow>> tasks = ref.watch(tasksProvider);
    final AsyncValue<FollowupSummaryModel> summary = ref.watch(
      followupSummaryProvider,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(context.strings.get('followUp')),
        actions: <Widget>[
          IconButton(
            key: FollowupScreen.escalateKey,
            tooltip: context.strings.get('escalateNow'),
            onPressed: () => _escalate(context, ref),
            icon: const Icon(Icons.escalator_warning_outlined),
          ),
          IconButton(
            key: FollowupScreen.mineToggleKey,
            tooltip: mine
                ? context.strings.get('showingMyTasks')
                : context.strings.get('showingWholeUnit'),
            onPressed: () =>
                ref.read(taskAssigneeProvider.notifier).setMine(!mine),
            icon: Icon(
              mine ? Icons.person_outline : Icons.groups_outlined,
              color: mine ? GoYeColors.navy : GoYeColors.green,
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Column(
            children: <Widget>[
              SegmentedButton<TaskScope>(
                segments: <ButtonSegment<TaskScope>>[
                  ButtonSegment<TaskScope>(
                    value: TaskScope.today,
                    label: Text(context.strings.get('today')),
                    icon: const Icon(Icons.today_outlined, size: 18),
                  ),
                  ButtonSegment<TaskScope>(
                    value: TaskScope.overdue,
                    label: Text(context.strings.get('overdue')),
                    icon: const Icon(Icons.schedule_outlined, size: 18),
                  ),
                  ButtonSegment<TaskScope>(
                    value: TaskScope.all,
                    label: Text(context.strings.get('all')),
                    icon: const Icon(Icons.list_alt, size: 18),
                  ),
                ],
                selected: <TaskScope>{scope},
                showSelectedIcon: false,
                onSelectionChanged: (Set<TaskScope> s) =>
                    ref.read(taskScopeProvider.notifier).select(s.first),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
      body: Column(
        children: <Widget>[
          summary.maybeWhen(
            data: (FollowupSummaryModel s) => _SummaryStrip(summary: s),
            orElse: () => const SizedBox.shrink(),
          ),
          Expanded(
            child: tasks.when(
              loading: () =>
                  LoadingState(message: context.strings.get('loadingReminders')),
              error: (Object e, StackTrace _) => ErrorState(
                message: e is ApiException
                    ? context.strings.errorText(e)
                    : context.strings.get('couldNotLoadReminders'),
                onRetry: () => ref.invalidate(tasksProvider),
              ),
              data: (List<TaskRow> rows) {
                if (rows.isEmpty) {
                  return EmptyState(
                    key: scope == TaskScope.overdue
                        ? FollowupScreen.overdueTabKey
                        : FollowupScreen.todayTabKey,
                    title: scope == TaskScope.overdue
                        ? context.strings.get('nothingOverdue')
                        : context.strings.get('nothingDue'),
                    message: scope == TaskScope.overdue
                        ? context.strings.get('everyReminderOnTime')
                        : context.strings.get('remindersAutoCreate'),
                    icon: Icons.task_alt,
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(tasksProvider);
                    ref.invalidate(followupSummaryProvider);
                  },
                  child: ListView.separated(
                    key: FollowupScreen.listKey,
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                    itemCount: rows.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int i) => _TaskCard(
                      task: rows[i],
                      onCompleted: () {
                        ref.invalidate(tasksProvider);
                        ref.invalidate(followupSummaryProvider);
                      },
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStrip extends StatelessWidget {
  const _SummaryStrip({required this.summary});

  final FollowupSummaryModel summary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      color: GoYeColors.surface,
      child: Row(
        children: <Widget>[
          _Pill(
            context.strings.get('dueToday'),
            summary.dueToday,
            GoYeColors.navy,
          ),
          const SizedBox(width: 10),
          _Pill(
            context.strings.get('overdue'),
            summary.overdue,
            summary.overdue > 0 ? GoYeColors.red : GoYeColors.green,
          ),
          const SizedBox(width: 10),
          _Pill(
            context.strings.get('doneThisWeek'),
            summary.doneThisWeek,
            GoYeColors.green,
          ),
          const Spacer(),
          Text(
            context.strings.get('percentComplete', <String, Object?>{
              'rate': summary.completionRate,
            }),
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: GoYeColors.navy,
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, this.value, this.color);

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '$value',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: GoYeColors.textMuted),
        ),
      ],
    );
  }
}

class _TaskCard extends ConsumerWidget {
  const _TaskCard({required this.task, required this.onCompleted});

  final TaskRow task;
  final VoidCallback onCompleted;

  IconData get _icon => switch (task.kind) {
    'call' => Icons.call_outlined,
    'pray' => Icons.volunteer_activism_outlined,
    'visit' => Icons.home_outlined,
    _ => Icons.repeat_outlined,
  };

  Future<void> _complete(BuildContext context, WidgetRef ref) async {
    final String? outcome = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => _OutcomeDialog(
        title: task.convertName,
        subtitle: taskKindLabel(task.kind, context.strings.language),
      ),
    );
    if (outcome == null) return;
    if (outcome.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.get('outcomeRequired'))),
        );
      }
      return;
    }
    try {
      await ref.read(followupRepositoryProvider).complete(task, outcome);
      onCompleted();
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.strings.errorText(e))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Color accent = task.overdue ? GoYeColors.red : GoYeColors.navy;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accent.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CircleAvatar(
                  radius: 18,
                  backgroundColor: accent.withValues(alpha: 0.10),
                  child: Icon(_icon, size: 18, color: accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        task.convertName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 15.5,
                        ),
                      ),
                      Text(
                        taskKindLabel(task.kind, context.strings.language),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: GoYeColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                if (task.done)
                  StatusChip(
                    label: context.strings.get('done'),
                    color: GoYeColors.green,
                    icon: Icons.check,
                  )
                else if (task.overdue)
                  StatusChip(
                    label: context.strings.get('lateLevel',
                        <String, Object?>{'level': task.escalationLevel}),
                    color: GoYeColors.red,
                  )
                else
                  StatusChip(
                    label: _dueLabel(task.dueAt),
                    color: GoYeColors.navy,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.schedule,
                  size: 14,
                  color: GoYeColors.textMuted,
                ),
                const SizedBox(width: 4),
                Text(
                  _stamp(task.dueAt),
                  style: const TextStyle(
                    fontSize: 12,
                    color: GoYeColors.textMuted,
                  ),
                ),
                if (task.assignedUserName != null) ...<Widget>[
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.person_outline,
                    size: 14,
                    color: GoYeColors.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      task.assignedUserName!,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: GoYeColors.textMuted,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                if (!task.done)
                  TextButton.icon(
                    onPressed: () => _complete(context, ref),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text(context.strings.get('done')),
                  ),
              ],
            ),
            if (task.outcome != null && task.outcome!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  '“${task.outcome}”',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontStyle: FontStyle.italic,
                    color: GoYeColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _dueLabel(DateTime due) {
    final DateTime now = DateTime.now();
    final int days = DateTime(
      due.year,
      due.month,
      due.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
    if (days == 0) return 'today';
    if (days == 1) return 'tomorrow';
    if (days == -1) return 'yesterday';
    return days < 0 ? '$days days ago' : 'in $days days';
  }

  static String _stamp(DateTime d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }
}

/// Asks for the note that closes a follow-up task.
///
/// A [StatefulWidget] with its own [TextEditingController] rather than a
/// controller created next to `showDialog`: the dialog fades out after it pops,
/// so disposing the controller the moment the future completes tears it down
/// while a TextField still depends on it ("A TextEditingController was used
/// after being disposed").
class _OutcomeDialog extends StatefulWidget {
  const _OutcomeDialog({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  State<_OutcomeDialog> createState() => _OutcomeDialogState();
}

class _OutcomeDialogState extends State<_OutcomeDialog> {
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(widget.subtitle),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            autofocus: true,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: context.strings.get('whatHappened'),
              hintText: context.strings.get('outcomeHint'),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.strings.get('cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_note.text.trim()),
          child: Text(context.strings.get('markDone')),
        ),
      ],
    );
  }
}

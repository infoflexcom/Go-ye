import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/language.dart';
import '../../data/session.dart';

/// What a task asks me to do, in words a volunteer can act on.
///
/// The rungs come from the API's ladder (D-10): Day 1 call, Day 3 pray, Day 7
/// visit, then a weekly check-in. The enum is the API's `task_kind`.
/// The reminder's name in the reader's language.
///
/// Takes the language rather than reading a global so the same function works
/// in a widget, in a test and in an export; an unknown kind falls back to the
/// raw code with underscores removed rather than showing a blank row.
String taskKindLabel(String kind, GoYeLanguage language) {
  final Strings strings = Strings(language);
  return switch (kind) {
    'call' => strings.get('taskCall'),
    'pray' => strings.get('taskPray'),
    'visit' => strings.get('taskVisit'),
    'weekly' => strings.get('taskWeekly'),
    'check_in' => strings.get('taskCheckIn'),
    _ => kind.replaceAll('_', ' '),
  };
}

/// A follow-up task as the "Today" list renders it.
class TaskRow {
  const TaskRow({
    required this.id,
    required this.convertId,
    required this.convertName,
    required this.kind,
    required this.dueAt,
    required this.status,
    required this.escalationLevel,
    required this.overdue,
    this.convertPhone,
    this.assignedUserName,
    this.outcome,
  });

  final String id;
  final String convertId;
  final String convertName;
  final String kind;
  final DateTime dueAt;
  final String status;
  final int escalationLevel;
  final bool overdue;
  final String? convertPhone;
  final String? assignedUserName;
  final String? outcome;

  bool get done => status == 'done' || status == 'completed';

  factory TaskRow.fromModel(FollowupTaskModel m) => TaskRow(
    id: m.id,
    convertId: m.convertId,
    convertName: m.convertName,
    kind: m.kind,
    dueAt: DateTime.tryParse(m.dueAt)?.toLocal() ?? DateTime.now(),
    status: m.status,
    escalationLevel: m.escalationLevel,
    overdue: m.overdue,
    convertPhone: m.convertPhone,
    assignedUserName: m.assignedUserName,
    outcome: m.outcome,
  );
}

/// The three views of the list the API supports.
enum TaskScope {
  today('today', 'Due today'),
  overdue('overdue', 'Overdue'),
  all('all', 'Everything');

  const TaskScope(this.apiValue, this.label);
  final String apiValue;
  final String label;
}

class TaskScopeController extends Notifier<TaskScope> {
  @override
  TaskScope build() => TaskScope.today;

  void select(TaskScope scope) => state = scope;
}

final NotifierProvider<TaskScopeController, TaskScope> taskScopeProvider =
    NotifierProvider<TaskScopeController, TaskScope>(TaskScopeController.new);

/// Only my own tasks, or the whole unit's? A worker wants the first; a pastor
/// opens the second to see who is behind.
class TaskAssignee extends Notifier<bool> {
  @override
  bool build() => true;

  void setMine(bool mine) => state = mine;
}

final NotifierProvider<TaskAssignee, bool> taskAssigneeProvider =
    NotifierProvider<TaskAssignee, bool>(TaskAssignee.new);

class FollowupRepository {
  FollowupRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<List<TaskRow>> tasks({
    required TaskScope scope,
    required bool mine,
  }) async {
    final ApiResponse<List<FollowupTaskModel>> res = await _api
        .followupControllerTasks(
          scope: scope.apiValue,
          assignee: mine ? 'me' : 'any',
        );
    return res.data.map(TaskRow.fromModel).toList();
  }

  Future<FollowupSummaryModel> summary() async {
    final ApiResponse<FollowupSummaryModel> res = await _api
        .followupControllerSummary();
    return res.data;
  }

  /// DONE + what happened. The outcome note is required by the API: "done" with
  /// no note tells the next worker nothing.
  Future<void> complete(TaskRow task, String outcome) async {
    await _api.followupControllerComplete(
      id: task.id,
      body: CompleteTaskDto(outcome: outcome),
    );
  }

  /// Runs the escalation pass now (the BullMQ worker also runs it). A leader can
  /// trigger it from the screen; Admin can pass a simulated clock, which the
  /// simulated-time test uses to prove the ladder.
  Future<Map<String, dynamic>> escalate({String? asOf}) async {
    final ApiResponse<Map<String, dynamic>> res = await _api
        .followupControllerEscalate(body: EscalateDto(asOf: asOf));
    return res.data;
  }
}

final Provider<FollowupRepository> followupRepositoryProvider =
    Provider<FollowupRepository>(FollowupRepository.new);

// ignore: unnecessary_underscores
final FutureProvider<List<TaskRow>> tasksProvider =
    FutureProvider<List<TaskRow>>((Ref ref) async {
      final TaskScope scope = ref.watch(taskScopeProvider);
      final bool mine = ref.watch(taskAssigneeProvider);
      return ref
          .watch(followupRepositoryProvider)
          .tasks(scope: scope, mine: mine);
    });

// ignore: unnecessary_underscores
final FutureProvider<FollowupSummaryModel> followupSummaryProvider =
    FutureProvider<FollowupSummaryModel>((Ref ref) async {
      return ref.watch(followupRepositoryProvider).summary();
    });

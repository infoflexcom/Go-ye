import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../data/session.dart' show apiClientProvider;
import 'converts_repository.dart';

/// What the person chose: the fields that change, plus the worker's name for the
/// detail screen to show while the change is still on its way to the server.
class ReassignChoice {
  const ReassignChoice({required this.changes, this.workerName});

  final Map<String, Object?> changes;
  final String? workerName;
}

/// Reassign a decision to a receiving parish and/or a follow-up worker.
///
/// The lists come from the server, which already limits them to the caller's own
/// subtree: parishes from the unit list (parish level only), workers from the
/// follow-up assignee list. The server checks the choice again on save.
class ConvertReassignSheet extends ConsumerStatefulWidget {
  const ConvertReassignSheet({super.key, required this.convert});

  static const Key parishKey = Key('reassign-parish');
  static const Key workerKey = Key('reassign-worker');
  static const Key continueKey = Key('reassign-continue');
  static const Key confirmKey = Key('reassign-confirm');

  final ConvertRow convert;

  @override
  ConsumerState<ConvertReassignSheet> createState() =>
      _ConvertReassignSheetState();
}

class _ConvertReassignSheetState extends ConsumerState<ConvertReassignSheet> {
  List<OrgUnitModel>? _parishes;
  List<FollowupAssigneeModel>? _workers;
  String? _error;
  late String? _parishId = widget.convert.assignedParishId;
  late String? _workerId = widget.convert.assignedFollowupUserId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final ApiClient api = ref.read(apiClientProvider);
    try {
      final List<OrgUnitModel> units =
          (await api.orgUnitsControllerList()).data;
      final List<FollowupAssigneeModel> people =
          (await api.followupControllerAssignees()).data;
      if (!mounted) return;
      setState(() {
        _parishes = units
            .where((OrgUnitModel u) => u.level == 'parish' && u.isActive)
            .toList();
        _workers = people;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = context.strings.errorText(e));
    }
  }

  /// The changed fields only. An unchanged parish or worker is not sent.
  Map<String, Object?> _changes() {
    final ConvertRow c = widget.convert;
    return <String, Object?>{
      if (_parishId != null && _parishId != c.assignedParishId)
        'assignedParishId': _parishId,
      if (_workerId != null && _workerId != c.assignedFollowupUserId)
        'assignedFollowupUserId': _workerId,
    };
  }

  Future<void> _continue() async {
    final Map<String, Object?> changes = _changes();
    final Strings strings = context.strings;
    if (changes.isEmpty) {
      setState(() => _error = strings.get('reassignNothingChanged'));
      return;
    }
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialog) => AlertDialog(
        title: Text(dialog.strings.get('reassignConfirmTitle')),
        content: Text(dialog.strings.get('reassignConfirmBody')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(dialog.strings.get('cancel')),
          ),
          FilledButton(
            key: ConvertReassignSheet.confirmKey,
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(dialog.strings.get('reassignConfirmAction')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    String? workerName;
    for (final FollowupAssigneeModel p in _workers ?? <FollowupAssigneeModel>[]) {
      if (p.id == _workerId) workerName = p.name;
    }
    Navigator.of(context).pop(
      ReassignChoice(changes: changes, workerName: workerName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Strings strings = context.strings;
    final List<OrgUnitModel>? parishes = _parishes;
    final List<FollowupAssigneeModel>? workers = _workers;
    final bool loaded = parishes != null && workers != null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                strings.get('reassignTitle'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (!loaded && _error == null)
                const Center(child: CircularProgressIndicator()),
              if (loaded) ...<Widget>[
                DropdownButtonFormField<String>(
                  key: ConvertReassignSheet.parishKey,
                  initialValue: parishes.any((OrgUnitModel u) => u.id == _parishId)
                      ? _parishId
                      : null,
                  decoration: InputDecoration(
                    labelText: strings.get('reassignParish'),
                    border: const OutlineInputBorder(),
                  ),
                  items: parishes
                      .map(
                        (OrgUnitModel u) => DropdownMenuItem<String>(
                          value: u.id,
                          child: Text(u.name),
                        ),
                      )
                      .toList(),
                  onChanged: (String? v) => setState(() => _parishId = v),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ConvertReassignSheet.workerKey,
                  initialValue: workers.any((FollowupAssigneeModel p) => p.id == _workerId)
                      ? _workerId
                      : null,
                  decoration: InputDecoration(
                    labelText: strings.get('reassignWorker'),
                    border: const OutlineInputBorder(),
                  ),
                  items: workers
                      .map(
                        (FollowupAssigneeModel p) => DropdownMenuItem<String>(
                          value: p.id,
                          child: Text('${p.name} · ${p.unitName}'),
                        ),
                      )
                      .toList(),
                  onChanged: (String? v) => setState(() => _workerId = v),
                ),
              ],
              if (_error != null) ...<Widget>[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Color(0xFFB3261E))),
              ],
              const SizedBox(height: 16),
              FilledButton(
                key: ConvertReassignSheet.continueKey,
                onPressed: loaded ? _continue : null,
                child: Text(strings.get('reassignContinue')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

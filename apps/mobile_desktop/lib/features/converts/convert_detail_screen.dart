import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/rejected_writes_banner.dart';
import '../../common/ui_states.dart';
import '../../common/write_text.dart';
import '../../data/session.dart';
import '../../data/sync_providers.dart';
import '../../theme/app_theme.dart';
import '../privacy/privacy_sheet.dart';
import 'convert_edit_sheet.dart';
import 'convert_permissions.dart';
import 'convert_reassign_sheet.dart';
import 'converts_repository.dart';
import 'converts_screen.dart' show stageColor;

/// One convert: contact details, the stage pipeline with its history, and the
/// promote-to-member action once they are Planted.
class ConvertDetailScreen extends ConsumerStatefulWidget {
  const ConvertDetailScreen({super.key, required this.convert});

  final ConvertRow convert;

  static const Key stageKey = Key('convert-detail-stage');
  static const Key historyKey = Key('convert-detail-history');
  static const Key promoteKey = Key('convert-detail-promote');
  static const Key privacyKey = Key('convert-detail-privacy');
  static const Key addedByKey = Key('convert-detail-added-by');
  static const Key editKey = Key('convert-detail-edit');
  static const Key reassignKey = Key('convert-detail-reassign');
  static const Key noticeKey = Key('convert-detail-notice');

  @override
  ConsumerState<ConvertDetailScreen> createState() =>
      _ConvertDetailScreenState();
}

class _ConvertDetailScreenState extends ConsumerState<ConvertDetailScreen> {
  late ConvertRow _convert = widget.convert;
  List<StageHistoryModel> _history = <StageHistoryModel>[];
  bool _busy = false;
  String? _message;

  /// Good news (saved, reassigned, saved on this phone), shown in green.
  String? _notice;

  @override
  void initState() {
    super.initState();
    if (!_convert.pending) _loadHistory();
  }

  Future<void> _loadHistory() async {
    try {
      final List<StageHistoryModel> history = await ref
          .read(convertsRepositoryProvider)
          .history(_convert.id);
      if (mounted) setState(() => _history = history);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _message = context.strings.errorText(e));
      }
    }
  }

  Future<void> _advance(String stage) async {
    setState(() {
      _busy = true;
      _message = null;
      _notice = null;
    });
    // A stage move is an edit: it goes through the queue, so it also works with
    // no signal and a refusal is reported like any other.
    final WriteReport report = await ref
        .read(convertsRepositoryProvider)
        .submitConvertChange(
          convert: _convert,
          changes: <String, Object?>{'stage': stage},
        );
    if (!mounted) return;
    if (report.outcome == WriteOutcome.rejected) {
      setState(() {
        _busy = false;
        _message = refusalSentence(context.strings, report.rejection);
      });
      return;
    }
    if (report.outcome == WriteOutcome.queued) {
      setState(() {
        _busy = false;
        _convert = _convert.withChanges(<String, Object?>{'stage': stage});
        _notice = context.strings.get('savedOnPhone');
      });
      ref.invalidate(convertsProvider);
      return;
    }
    final ConvertRow fresh = await ref
        .read(convertsRepositoryProvider)
        .get(_convert.id)
        .catchError((Object error) => _convert);
    if (!mounted) return;
    setState(() {
      _convert = fresh;
      _busy = false;
    });
    ref.invalidate(convertsProvider);
    await _loadHistory();
  }

  /// Saves an edit or a reassignment and says what became of it.
  ///
  /// [updated] is the row as it will read once saved: shown at once when the change
  /// is kept on the phone, so the person sees their change without waiting.
  Future<void> _submitChange(
    Map<String, Object?> changes,
    ConvertRow updated,
    String doneKey,
  ) async {
    setState(() {
      _busy = true;
      _message = null;
      _notice = null;
    });
    final WriteReport report = await ref
        .read(convertsRepositoryProvider)
        .submitConvertChange(convert: _convert, changes: changes);
    if (!mounted) return;
    if (report.outcome == WriteOutcome.rejected) {
      setState(() {
        _busy = false;
        _message = refusalSentence(context.strings, report.rejection);
      });
      return;
    }
    final bool queued = report.outcome == WriteOutcome.queued;
    setState(() {
      _busy = false;
      _convert = updated;
      _notice = context.strings.get(queued ? 'savedOnPhone' : doneKey);
    });
    ref.invalidate(convertsProvider);
    if (queued) return;
    // Sent: read the server's copy, so the version and the names are its own.
    final ConvertRow fresh = await ref
        .read(convertsRepositoryProvider)
        .get(_convert.id)
        .catchError((Object error) => _convert);
    if (mounted) setState(() => _convert = fresh);
  }

  Future<void> _edit() async {
    final ConvertPermissions perm =
        ConvertPermissions.of(ref.read(sessionProvider), _convert);
    final Map<String, Object?>? changes =
        await showModalBottomSheet<Map<String, Object?>>(
          context: context,
          isScrollControlled: true,
          builder: (BuildContext sheet) => ConvertEditSheet(
            convert: _convert,
            fullEdit: perm.canEditAll,
          ),
        );
    if (changes == null || !mounted) return;
    if (changes.isEmpty) {
      setState(() {
        _message = null;
        _notice = context.strings.get('nothingChanged');
      });
      return;
    }
    await _submitChange(changes, _convert.withChanges(changes), 'changesSaved');
  }

  Future<void> _reassign() async {
    final ReassignChoice? choice = await showModalBottomSheet<ReassignChoice>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheet) => ConvertReassignSheet(convert: _convert),
    );
    if (choice == null || !mounted) return;
    final ConvertRow updated = _convert
        .withChanges(choice.changes)
        .copyWith(assignedFollowupUserName: choice.workerName);
    await _submitChange(choice.changes, updated, 'reassignedDone');
  }

  /// Pick someone in scope to follow this decision up. The list comes from the
  /// server, which already limits it to the caller's own branch (Admin: anyone).
  Future<void> _pickFollowUp() async {
    if (_convert.pending) return;
    final ApiClient api = ref.read(apiClientProvider);
    List<FollowupAssigneeModel> people;
    try {
      people = (await api.followupControllerAssignees()).data;
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = context.strings.errorText(e));
      return;
    }
    if (!mounted) return;
    final FollowupAssigneeModel? chosen =
        await showModalBottomSheet<FollowupAssigneeModel>(
          context: context,
          builder: (BuildContext sheet) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Text(
                  sheet.strings.get('chooseFollowUp'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                if (people.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(sheet.strings.get('noAssignable')),
                  ),
                for (final FollowupAssigneeModel p in people)
                  ListTile(
                    key: Key('assignee-${p.id}'),
                    title: Text(p.name),
                    subtitle: Text('${p.role} · ${p.unitName}'),
                    onTap: () => Navigator.of(sheet).pop(p),
                  ),
              ],
            ),
          ),
        );
    if (chosen == null || !mounted) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final ConvertRow fresh = await ref
          .read(convertsRepositoryProvider)
          .assignFollowup(_convert.id, chosen.id);
      if (!mounted) return;
      setState(() {
        _convert = fresh;
        _busy = false;
      });
      ref.invalidate(convertsProvider);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = e.statusCode == 403
              ? context.strings.get('readOnlyOtherUnit')
              : context.strings.errorText(e);
        });
      }
    }
  }

  Widget _followUpRow(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        SizedBox(
          width: 110,
          child: Text(
            context.strings.get('followUpBy'),
            style: const TextStyle(fontSize: 12.5, color: GoYeColors.textMuted),
          ),
        ),
        Expanded(
          child: Text(
            _convert.assignedFollowupUserName ?? '—',
            style: const TextStyle(fontSize: 14),
          ),
        ),
        if (!_convert.pending &&
            ConvertPermissions.of(ref.read(sessionProvider), _convert).canReassign)
          TextButton(
            key: const Key('convert-detail-assign-followup'),
            onPressed: _busy ? null : _pickFollowUp,
            child: Text(context.strings.get('assignFollowUp')),
          ),
      ],
    ),
  );

  Future<void> _promote() async {
    setState(() => _busy = true);
    try {
      final ApiClient api = ref.read(apiClientProvider);
      await api.convertsControllerPromote(
        id: _convert.id,
        body: const PromoteConvertDto(),
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _message = context.strings.get('promoted');
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = context.strings.errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final int index = _convert.stageIndex;
    final bool planted = _convert.stage == convertStages.last;
    final ConvertPermissions perm =
        ConvertPermissions.of(ref.watch(sessionProvider), _convert);

    return Scaffold(
      appBar: AppBar(
        title: Text(_convert.fullName),
        actions: <Widget>[
          IconButton(
            key: ConvertDetailScreen.privacyKey,
            tooltip: context.strings.get('privacyTooltip'),
            icon: const Icon(Icons.privacy_tip_outlined),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (BuildContext context) => PrivacySheet(
                entity: 'converts',
                id: _convert.id,
                name: _convert.fullName,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          RejectedWritesBanner(pathPrefix: '/converts/${_convert.id}'),
          // At the top: the list builds lazily, so a message at the bottom can be
          // off screen when the person has just acted.
          if (_notice != null)
            Padding(
              key: ConvertDetailScreen.noticeKey,
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _notice!,
                style: const TextStyle(color: GoYeColors.green),
              ),
            ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                _message!,
                style: TextStyle(
                  color: _message!.startsWith('Promoted')
                      ? GoYeColors.green
                      : GoYeColors.red,
                ),
              ),
            ),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Color(0xFFE3E6EB)),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          _convert.fullName,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      StatusChip(
                        label: _convert.stage,
                        color: stageColor(_convert.stage),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _detail(context.strings.get('phone'), _convert.phone ?? '—'),
                  _detail(context.strings.get('address'), _convert.address ?? '—'),
                  _detail(
                    context.strings.get('language'),
                    _convert.language ?? '—',
                  ),
                  _detail(
                    context.strings.get('decisionDate'),
                    formatDate(_convert.decisionDate),
                  ),
                  _detail(
                    context.strings.get('unit'),
                    _convert.ownerUnitName ?? _convert.ownerOrgUnitId,
                  ),
                  _detail(
                    context.strings.get('addedBy'),
                    _convert.registeredByName ?? '—',
                    key: ConvertDetailScreen.addedByKey,
                  ),
                  _followUpRow(context),
                  if (_convert.pending)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: StatusChip(
                        label: context.strings.get('pendingBadge'),
                        color: Color(0xFFB26A00),
                        icon: Icons.sync,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!_convert.pending && (perm.canEdit || perm.canReassign))
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (perm.canEdit)
                    OutlinedButton.icon(
                      key: ConvertDetailScreen.editKey,
                      onPressed: _busy ? null : _edit,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: Text(context.strings.get('editDecision')),
                    ),
                  if (perm.canReassign)
                    OutlinedButton.icon(
                      key: ConvertDetailScreen.reassignKey,
                      onPressed: _busy ? null : _reassign,
                      icon: const Icon(Icons.swap_horiz, size: 18),
                      label: Text(context.strings.get('reassignDecision')),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          Text(
            context.strings.get('journey'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          for (int i = 0; i < convertStages.length; i++)
            ListTile(
              key: i == index ? ConvertDetailScreen.stageKey : null,
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: i <= index
                    ? stageColor(convertStages[i])
                    : const Color(0xFFE3E6EB),
                child: i < index
                    ? const Icon(Icons.check, size: 14, color: Colors.white)
                    : Text(
                        '${i + 1}',
                        style: TextStyle(
                          fontSize: 11,
                          color: i == index ? Colors.white : GoYeColors.textMuted,
                        ),
                      ),
              ),
              title: Text(convertStages[i]),
              trailing: i == index + 1
                  ? TextButton(
                      onPressed: _busy ? null : () => _advance(convertStages[i]),
                      child: Text(context.strings.get('moveHere')),
                    )
                  : null,
            ),
          if (planted)
            FilledButton.icon(
              key: ConvertDetailScreen.promoteKey,
              onPressed: _busy ? null : _promote,
              icon: const Icon(Icons.how_to_reg),
              label: Text(context.strings.get('promoteToMember')),
            ),
          const SizedBox(height: 20),
          Text(
            context.strings.get('history'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          if (_history.isEmpty)
            Padding(
              key: ConvertDetailScreen.historyKey,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                context.strings.get('noHistoryYet'),
                style: const TextStyle(color: GoYeColors.textMuted),
              ),
            )
          else
            Column(
              key: ConvertDetailScreen.historyKey,
              children: <Widget>[
                for (final StageHistoryModel h in _history)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history, size: 18),
                    title: Text('${h.fromStage} → ${h.toStage}'),
                    subtitle: Text(
                      DateTime.tryParse(h.changedAt)
                              ?.toLocal()
                              .toString()
                              .substring(0, 16) ??
                          h.changedAt,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _detail(String label, String value, {Key? key}) => Padding(
    key: key,
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, color: GoYeColors.textMuted),
          ),
        ),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 14))),
      ],
    ),
  );
}

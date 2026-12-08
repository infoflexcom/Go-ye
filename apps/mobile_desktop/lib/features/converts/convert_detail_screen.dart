import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/ui_states.dart';
import '../../data/session.dart' show apiClientProvider;
import '../../theme/app_theme.dart';
import '../privacy/privacy_sheet.dart';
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

  @override
  ConsumerState<ConvertDetailScreen> createState() =>
      _ConvertDetailScreenState();
}

class _ConvertDetailScreenState extends ConsumerState<ConvertDetailScreen> {
  late ConvertRow _convert = widget.convert;
  List<StageHistoryModel> _history = <StageHistoryModel>[];
  bool _busy = false;
  String? _message;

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
      if (mounted) setState(() => _message = e.message);
    }
  }

  Future<void> _advance(String stage) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ref
          .read(convertsRepositoryProvider)
          .changeStage(_convert, stage);
      final ConvertRow fresh = await ref
          .read(convertsRepositoryProvider)
          .get(_convert.id);
      if (!mounted) return;
      setState(() {
        _convert = fresh;
        _busy = false;
      });
      ref.invalidate(convertsProvider);
      await _loadHistory();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = e.statusCode == 403
              ? 'This convert belongs to another unit, so it is read-only for you.'
              : e.message;
        });
      }
    }
  }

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
          _message = 'Promoted to the member register.';
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _message = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final int index = _convert.stageIndex;
    final bool planted = _convert.stage == convertStages.last;

    return Scaffold(
      appBar: AppBar(
        title: Text(_convert.fullName),
        actions: <Widget>[
          IconButton(
            key: ConvertDetailScreen.privacyKey,
            tooltip: 'Privacy: export, withdraw consent or remove my data',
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
                  _detail('Phone', _convert.phone ?? '—'),
                  _detail('Address', _convert.address ?? '—'),
                  _detail('Language', _convert.language ?? '—'),
                  _detail(
                    'Decision date',
                    formatDate(_convert.decisionDate),
                  ),
                  _detail('Unit', _convert.ownerUnitName ?? _convert.ownerOrgUnitId),
                  if (_convert.pending)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: StatusChip(
                        label: 'Saved on this device — waiting to sync',
                        color: Color(0xFFB26A00),
                        icon: Icons.sync,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text('Journey', style: Theme.of(context).textTheme.titleLarge),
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
                      child: const Text('Move here'),
                    )
                  : null,
            ),
          if (planted)
            FilledButton.icon(
              key: ConvertDetailScreen.promoteKey,
              onPressed: _busy ? null : _promote,
              icon: const Icon(Icons.how_to_reg),
              label: const Text('Promote to member'),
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
          const SizedBox(height: 20),
          Text('History', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          if (_history.isEmpty)
            const Padding(
              key: ConvertDetailScreen.historyKey,
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'The database records every stage change. None yet.',
                style: TextStyle(color: GoYeColors.textMuted),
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

  Widget _detail(String label, String value) => Padding(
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

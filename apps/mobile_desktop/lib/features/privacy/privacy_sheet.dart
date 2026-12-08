import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../theme/app_theme.dart';
import 'privacy_repository.dart';

/// 4.3 — the per-record privacy sheet: what we hold, what was agreed, and the
/// two actions a data subject is entitled to.
///
/// Erasure is one tap *for the person asking*, which means the app must not hide
/// it behind a support ticket or a settings maze — but it also must not be a
/// mis-tap away from destroying a record, so the confirmation names the person and
/// says what cannot be undone.
class PrivacySheet extends ConsumerStatefulWidget {
  const PrivacySheet({
    super.key,
    required this.entity,
    required this.id,
    required this.name,
  });

  /// `converts` or `members`.
  final String entity;
  final String id;
  final String name;

  static const Key exportKey = Key('privacy-export');
  static const Key withdrawKey = Key('privacy-withdraw');
  static const Key eraseKey = Key('privacy-erase');
  static const Key consentKey = Key('privacy-consent-text');

  @override
  ConsumerState<PrivacySheet> createState() => _PrivacySheetState();
}

class _PrivacySheetState extends ConsumerState<PrivacySheet> {
  bool _busy = false;
  String? _result;
  String? _error;

  Future<void> _run(Future<String> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final String message = await action();
      if (mounted) setState(() => _result = message);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on Exception catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
    final String document = await ref
        .read(privacyRepositoryProvider)
        .exportPerson(widget.entity, widget.id);
    // The document is shown, not written to a file: it contains everything about
    // the person, and a stray file in a shared Downloads folder is exactly the
    // data leak this screen exists to prevent. The worker reads it out or copies
    // it deliberately.
    if (!mounted) return '';
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text('Everything held about ${widget.name}'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(
              document,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    return 'Export ready.';
  });

  Future<void> _withdraw() async {
    final bool? confirmed = await _confirm(
      title: 'Withdraw consent?',
      body:
          '${widget.name} will stop being contacted. Pending reminders are '
          'cancelled and the record stops appearing in follow-up lists. The '
          'record itself stays (7 years, then anonymised).',
      confirmLabel: 'Withdraw consent',
    );
    if (confirmed != true) return;
    await _run(() async {
      await ref
          .read(privacyRepositoryProvider)
          .withdrawConsent(widget.entity, widget.id);
      return 'Consent withdrawn. Contact has stopped.';
    });
  }

  Future<void> _erase() async {
    final bool? confirmed = await _confirm(
      title: 'Remove my data?',
      body:
          'Every identifying detail about ${widget.name} (name, phone, address, '
          'notes, gender, age) will be cleared now. This cannot be undone. The '
          'record survives without those details so the church\'s totals stay '
          'correct, and an audit note records what was cleared.',
      confirmLabel: 'Remove the data',
      destructive: true,
    );
    if (confirmed != true) return;
    await _run(() async {
      final ErasureResultModel result = await ref
          .read(privacyRepositoryProvider)
          .erase(widget.entity, widget.id);
      return 'Data removed. ${result.clearedFields.length} field(s) cleared.';
    });
  }

  Future<bool?> _confirm({
    required String title,
    required String body,
    required String confirmLabel,
    bool destructive = false,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: destructive
                ? FilledButton.styleFrom(backgroundColor: GoYeColors.red)
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<ConsentModel> consent = ref.watch(
      consentForProvider((entity: widget.entity, id: widget.id)),
    );
    final AsyncValue<ConsentTextModel> text = ref.watch(consentTextProvider);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Privacy — ${widget.name}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              const Text(
                'What the church holds, what was agreed, and what can be removed.',
                style: TextStyle(color: GoYeColors.textMuted),
              ),
              const SizedBox(height: 16),
              consent.when(
                loading: () => const LinearProgressIndicator(),
                error: (Object e, StackTrace _) => Text(
                  'Consent history unavailable: $e',
                  style: const TextStyle(color: GoYeColors.red),
                ),
                data: (ConsentModel c) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          c.granted ? Icons.verified_user : Icons.gpp_bad,
                          color: c.granted ? GoYeColors.green : GoYeColors.red,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          c.granted ? 'Consent given' : 'Consent withdrawn',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        Text(
                          'text ${c.textVersion}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: GoYeColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    if (c.timestamp != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('Recorded ${_date(c.timestamp!)}'),
                      ),
                    if (c.history.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      const Text('Consent history'),
                      for (final ConsentEventModel e in c.history)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            '• ${e.action} — ${_date(e.createdAt)}'
                            '${e.note == null || e.note!.isEmpty ? '' : ' (${e.note})'}',
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              ExpansionTile(
                key: PrivacySheet.consentKey,
                tilePadding: EdgeInsets.zero,
                title: const Text('The wording they agreed to'),
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      text.maybeWhen(
                        data: (ConsentTextModel t) => t.text,
                        orElse: () => 'Loading the current consent text…',
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              const Divider(),
              if (_busy) const LinearProgressIndicator(),
              if (_result != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _result!,
                    style: const TextStyle(color: GoYeColors.green),
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: GoYeColors.red),
                  ),
                ),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  OutlinedButton.icon(
                    key: PrivacySheet.exportKey,
                    onPressed: _busy ? null : _export,
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('Export my data'),
                  ),
                  OutlinedButton.icon(
                    key: PrivacySheet.withdrawKey,
                    onPressed: _busy ? null : _withdraw,
                    icon: const Icon(Icons.pause_circle_outline),
                    label: const Text('Withdraw consent'),
                  ),
                  FilledButton.icon(
                    key: PrivacySheet.eraseKey,
                    style: FilledButton.styleFrom(
                      backgroundColor: GoYeColors.red,
                    ),
                    onPressed: _busy ? null : _erase,
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: const Text('Remove my data'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _date(String iso) {
  final DateTime? parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  final DateTime local = parsed.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// Consent for one record, keyed so the sheet and any future screen share it.
final FutureProviderFamily<ConsentModel, ({String entity, String id})>
consentForProvider =
    FutureProvider.family<ConsentModel, ({String entity, String id})>(
      (Ref ref, ({String entity, String id}) key) =>
          ref.watch(privacyRepositoryProvider).consent(key.entity, key.id),
    );

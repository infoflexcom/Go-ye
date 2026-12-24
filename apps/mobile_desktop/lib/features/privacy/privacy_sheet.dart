import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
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

  /// The dialog's confirm button. It carries the same label as the button that
  /// opened the dialog (`Withdraw consent`), so tests — and screen readers —
  /// need something else to tell the two apart.
  static const Key confirmKey = Key('privacy-confirm');

  @override
  ConsumerState<PrivacySheet> createState() => _PrivacySheetState();
}

class _PrivacySheetState extends ConsumerState<PrivacySheet> {
  bool _busy = false;
  String? _result;
  String? _error;

  /// The strings for the language in force, captured before an await.
  ///
  /// `context` is not safe to touch after one (the sheet may be gone, and the
  /// language may have changed under it), so every async step reads the
  /// catalogue up front and the `mounted` guard then only decides whether to
  /// paint.
  Strings get _t => ref.read(stringsProvider);

  /// Runs one privacy action and reports its outcome.
  ///
  /// The caller supplies [waitForDismissal]: a few actions open a dialog of
  /// their own (the export shows the document, the confirmations ask first) and
  /// the request's spinner must not sit under that dialog. It used to: `_busy`
  /// stayed true until the dialog closed, so the indeterminate progress bar kept
  /// animating and nothing in the app would ever settle — which is a bug in a
  /// test harness and in a real desktop window alike.
  Future<void> _run(
    Future<String> Function() action, {
    bool waitForDismissal = false,
  }) async {
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final String message = await action();
      if (mounted) setState(() => _result = message);
      if (waitForDismissal) return;
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = _t.errorText(e));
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
    // The work is done; from here on the dialog is what the user is looking at.
    setState(() => _busy = false);
    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(
          _t.get(
            'everythingHeldAbout',
            <String, Object?>{'name': widget.name},
          ),
        ),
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
            child: Text(_t.get('close')),
          ),
        ],
      ),
    );
    return _t.get('exportReady');
  }, waitForDismissal: true);

  Future<void> _withdraw() async {
    final Strings t = _t;
    final bool? confirmed = await _confirm(
      title: t.get('withdrawConsentQuestion'),
      body: t.get(
        'withdrawConsentExplanation',
        <String, Object?>{'name': widget.name},
      ),
      confirmLabel: t.get('withdrawConsent'),
    );
    if (confirmed != true) return;
    await _run(() async {
      await ref
          .read(privacyRepositoryProvider)
          .withdrawConsent(widget.entity, widget.id);
      return t.get('consentWithdrawn');
    });
  }

  Future<void> _erase() async {
    final Strings t = _t;
    final bool? confirmed = await _confirm(
      title: t.get('removeMyDataQuestion'),
      body: t.get(
        'eraseExplanation',
        <String, Object?>{'name': widget.name},
      ),
      confirmLabel: t.get('removeTheData'),
      destructive: true,
    );
    if (confirmed != true) return;
    await _run(() async {
      final ErasureResultModel result = await ref
          .read(privacyRepositoryProvider)
          .erase(widget.entity, widget.id);
      return t.get(
        'dataRemoved',
        <String, Object?>{'count': result.clearedFields.length},
      );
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
            child: Text(context.strings.get('cancel')),
          ),
          FilledButton(
            key: PrivacySheet.confirmKey,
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
                context.strings.get(
                  'privacyFor',
                  <String, Object?>{'name': widget.name},
                ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                context.strings.get('privacySubtitle'),
                style: const TextStyle(color: GoYeColors.textMuted),
              ),
              const SizedBox(height: 16),
              consent.when(
                loading: () => const LinearProgressIndicator(),
                error: (Object e, StackTrace _) => Text(
                  context.strings.get(
                    'consentHistoryUnavailable',
                    <String, Object?>{'error': e},
                  ),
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
                          c.granted
                              ? context.strings.get('consentGiven')
                              : context.strings.get('consentWithdrawnEntry'),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        Text(
                          context.strings.get(
                            'textVersion',
                            <String, Object?>{'version': c.textVersion},
                          ),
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
                        child: Text(
                          context.strings.get(
                            'recordedOn',
                            <String, Object?>{'date': _date(c.timestamp!)},
                          ),
                        ),
                      ),
                    if (c.history.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(context.strings.get('consentHistory')),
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
                title: Text(context.strings.get('wordingAgreedTo')),
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      text.maybeWhen(
                        data: (ConsentTextModel t) => t.text,
                        orElse: () =>
                            context.strings.get('loadingConsentText'),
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
                    label: Text(context.strings.get('exportMyData')),
                  ),
                  OutlinedButton.icon(
                    key: PrivacySheet.withdrawKey,
                    onPressed: _busy ? null : _withdraw,
                    icon: const Icon(Icons.pause_circle_outline),
                    label: Text(context.strings.get('withdrawConsent')),
                  ),
                  FilledButton.icon(
                    key: PrivacySheet.eraseKey,
                    style: FilledButton.styleFrom(
                      backgroundColor: GoYeColors.red,
                    ),
                    onPressed: _busy ? null : _erase,
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: Text(context.strings.get('removeMyData')),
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
///
/// The type is inferred: Riverpod 3 removed the `FutureProviderFamily` class this
/// used to name explicitly.
final consentForProvider =
    FutureProvider.family<ConsentModel, ({String entity, String id})>(
      (Ref ref, ({String entity, String id}) key) =>
          ref.watch(privacyRepositoryProvider).consent(key.entity, key.id),
    );

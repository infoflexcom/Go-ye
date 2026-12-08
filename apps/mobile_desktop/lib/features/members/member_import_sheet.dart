import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../theme/app_theme.dart';
import 'members_repository.dart';

/// CSV import (Excel: "Save as CSV").
///
/// There is no file picker plugin in the dependency set, so the sheet accepts
/// pasted CSV text — which is also the fastest path on a phone: export from
/// WhatsApp/Excel, copy, paste. The API validates every row on its own and
/// answers with what it created, which duplicates it warned about, and which
/// rows it rejected. Nothing is silently dropped.
class MemberImportSheet extends ConsumerStatefulWidget {
  const MemberImportSheet({super.key});

  static const Key csvFieldKey = Key('member-import-csv');
  static const Key runKey = Key('member-import-run');
  static const Key resultKey = Key('member-import-result');

  /// The header the API expects, shown so nobody has to guess.
  static const String expectedHeader =
      'full_name,phone,email,gender,date_of_birth,address,marital_status,'
      'department,date_joined,org_unit_id';

  @override
  ConsumerState<MemberImportSheet> createState() => _MemberImportSheetState();
}

class _MemberImportSheetState extends ConsumerState<MemberImportSheet> {
  final TextEditingController _csv = TextEditingController();
  bool _busy = false;
  String? _error;
  ImportMembersResultModel? _result;

  @override
  void dispose() {
    _csv.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    final String text = _csv.text.trim();
    if (text.isEmpty) {
      setState(() => _error = context.strings.get('pasteCsvFirst'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final ImportMembersResultModel result = await ref
          .read(membersRepositoryProvider)
          .importCsv(text);
      if (!mounted) return;
      ref.invalidate(membersProvider);
      setState(() {
        _busy = false;
        _result = result;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = context.strings.errorText(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(Icons.upload_file, color: GoYeColors.navy),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    context.strings.get('importMembers'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(_result != null),
                  child: Text(
                    _result == null
                        ? context.strings.get('cancel')
                        : context.strings.get('close'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(context.strings.get('excelCsvHint')),
            const SizedBox(height: 10),
            SelectableText(
              MemberImportSheet.expectedHeader,
              style: const TextStyle(fontSize: 11.5, color: GoYeColors.textMuted),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                TextButton.icon(
                  onPressed: () async {
                    final ClipboardData? data =
                        await Clipboard.getData(Clipboard.kTextPlain);
                    if (data?.text != null) {
                      _csv.text = data!.text!;
                      setState(() {});
                    }
                  },
                  icon: const Icon(Icons.content_paste, size: 18),
                  label: Text(context.strings.get('pasteFromClipboard')),
                ),
              ],
            ),
            TextField(
              key: MemberImportSheet.csvFieldKey,
              controller: _csv,
              minLines: 6,
              maxLines: 12,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5),
              decoration: const InputDecoration(
                hintText: 'full_name,phone,...\nGrace Adeyemi,+234801...,...',
                border: OutlineInputBorder(),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _error!,
                  style: const TextStyle(color: GoYeColors.red),
                ),
              ),
            if (_result != null)
              Padding(
                key: MemberImportSheet.resultKey,
                padding: const EdgeInsets.only(top: 14),
                child: _ImportResult(result: _result!),
              ),
            const SizedBox(height: 14),
            FilledButton.icon(
              key: MemberImportSheet.runKey,
              onPressed: _busy ? null : _run,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.playlist_add_check),
              label: Text(context.strings.get('importRows')),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportResult extends StatelessWidget {
  const _ImportResult({required this.result});

  final ImportMembersResultModel result;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: GoYeColors.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE3E6EB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              StatusChip(
                label: context.strings.get(
                  'rowsAdded',
                  <String, Object?>{'count': result.created},
                ),
                color: GoYeColors.green,
                icon: Icons.check_circle_outline,
              ),
              const SizedBox(width: 8),
              if (result.duplicates > 0)
                StatusChip(
                  label: context.strings.get(
                    'duplicatePhones',
                    <String, Object?>{'count': result.duplicates},
                  ),
                  color: const Color(0xFFB26A00),
                  icon: Icons.warning_amber_rounded,
                ),
            ],
          ),
          if (result.errors.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              context.strings.get(
                'rowsRejected',
                <String, Object?>{'count': result.errors.length},
              ),
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: GoYeColors.red,
              ),
            ),
            for (final Map<String, dynamic> e
                in result.errors.take(8))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  context.strings.get('rowError', <String, Object?>{
                    'row': e['row'] ?? '?',
                    'message': '${e['message'] ?? e}',
                  }),
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

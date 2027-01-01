import 'package:flutter/material.dart';

import '../../common/language.dart';
import 'converts_repository.dart';

/// Edit a decision. Returns only the fields that changed, under the API's names.
///
/// A full editor sees every field. A follow-up worker (`fullEdit: false`) sees the
/// other fields read-only and may change the stage and the notes only.
class ConvertEditSheet extends StatefulWidget {
  const ConvertEditSheet({
    super.key,
    required this.convert,
    required this.fullEdit,
  });

  static const Key nameKey = Key('convert-edit-name');
  static const Key phoneKey = Key('convert-edit-phone');
  static const Key addressKey = Key('convert-edit-address');
  static const Key languageKey = Key('convert-edit-language');
  static const Key stageKey = Key('convert-edit-stage');
  static const Key statusKey = Key('convert-edit-status');
  static const Key notesKey = Key('convert-edit-notes');
  static const Key saveKey = Key('convert-edit-save');

  final ConvertRow convert;
  final bool fullEdit;

  @override
  State<ConvertEditSheet> createState() => _ConvertEditSheetState();
}

class _ConvertEditSheetState extends State<ConvertEditSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.convert.fullName,
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.convert.phone ?? '',
  );
  late final TextEditingController _address = TextEditingController(
    text: widget.convert.address ?? '',
  );
  late final TextEditingController _notes = TextEditingController(
    text: widget.convert.notes ?? '',
  );
  late String? _language = _knownLanguage(widget.convert.language);
  late String _stage = widget.convert.stage;
  late String _status = widget.convert.status == 'inactive'
      ? 'inactive'
      : 'active';

  /// A language the dropdown offers, or null: a dropdown whose value is not one of
  /// its items fails at build time, and a stored value may be one this build lacks.
  static String? _knownLanguage(String? stored) {
    for (final GoYeLanguage l in GoYeLanguage.values) {
      if (l.apiCode == stored) return l.apiCode;
    }
    return null;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// The fields that differ from the decision as it was opened. Empty text is
  /// not sent: the server reads an absent field as "leave it alone", so a cleared
  /// box is not a way to erase a value.
  Map<String, Object?> _changes() {
    final ConvertRow c = widget.convert;
    final Map<String, Object?> out = <String, Object?>{};

    void text(String key, String current, String? original) {
      final String value = current.trim();
      if (value.isNotEmpty && value != (original ?? '')) out[key] = value;
    }

    if (widget.fullEdit) {
      text('fullName', _name.text, c.fullName);
      text('phone', _phone.text, c.phone);
      text('address', _address.text, c.address);
      if (_language != null && _language != c.language) {
        out['language'] = _language;
      }
      if (_status != c.status) out['status'] = _status;
    }
    if (_stage != c.stage) out['stage'] = _stage;
    text('notes', _notes.text, c.notes);
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final Strings strings = context.strings;
    final bool full = widget.fullEdit;
    final EdgeInsets pad = MediaQuery.viewInsetsOf(context);

    return Padding(
      padding: EdgeInsets.only(bottom: pad.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                strings.get('editDecisionTitle'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (!full) ...<Widget>[
                const SizedBox(height: 8),
                Text(strings.get('stageNotesOnly')),
              ],
              const SizedBox(height: 12),
              TextField(
                key: ConvertEditSheet.nameKey,
                controller: _name,
                enabled: full,
                decoration: InputDecoration(
                  labelText: strings.get('fieldName'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: ConvertEditSheet.phoneKey,
                controller: _phone,
                enabled: full,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: strings.get('phone'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: ConvertEditSheet.addressKey,
                controller: _address,
                enabled: full,
                decoration: InputDecoration(
                  labelText: strings.get('address'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ConvertEditSheet.languageKey,
                initialValue: _language,
                decoration: InputDecoration(
                  labelText: strings.get('language'),
                  border: const OutlineInputBorder(),
                ),
                items: GoYeLanguage.values
                    .map(
                      (GoYeLanguage l) => DropdownMenuItem<String>(
                        value: l.apiCode,
                        child: Text(l.label),
                      ),
                    )
                    .toList(),
                onChanged: full
                    ? (String? v) => setState(() => _language = v)
                    : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ConvertEditSheet.stageKey,
                initialValue: _stage,
                decoration: InputDecoration(
                  labelText: strings.get('fieldStage'),
                  border: const OutlineInputBorder(),
                ),
                items: convertStages
                    .map(
                      (String s) => DropdownMenuItem<String>(
                        value: s,
                        child: Text(s),
                      ),
                    )
                    .toList(),
                onChanged: (String? v) {
                  if (v != null) setState(() => _stage = v);
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ConvertEditSheet.statusKey,
                initialValue: _status,
                decoration: InputDecoration(
                  labelText: strings.get('fieldStatus'),
                  border: const OutlineInputBorder(),
                ),
                items: <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(
                    value: 'active',
                    child: Text(strings.get('statusActive')),
                  ),
                  DropdownMenuItem<String>(
                    value: 'inactive',
                    child: Text(strings.get('statusInactive')),
                  ),
                ],
                onChanged: full
                    ? (String? v) {
                        if (v != null) setState(() => _status = v);
                      }
                    : null,
              ),
              const SizedBox(height: 12),
              TextField(
                key: ConvertEditSheet.notesKey,
                controller: _notes,
                minLines: 2,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: strings.get('fieldNotes'),
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                key: ConvertEditSheet.saveKey,
                onPressed: () => Navigator.of(context).pop(_changes()),
                child: Text(strings.get('saveChanges')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

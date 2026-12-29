import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';
import 'units_screen.dart';

/// Edit one unit's own details: name, code, address and the leader contact
/// printed against it.
///
/// The write side already existed — `PATCH /org-units/:id` (Admin, or the
/// leader of the subtree the unit sits in; RLS is the backstop) — but the
/// app only ever called it to hand a *new* unit to its leader. There was no
/// way to fix a mistyped parish name or a leader's changed phone number
/// without leaving the app. This sheet is that missing surface; creating a
/// child level stays in [UnitFormSheet], and moving a unit stays API-only
/// for now.
///
/// An optional field left blank is sent as null, which the API reads as
/// "keep the current value" (its UPDATE is COALESCE-based), so this form can
/// change a value or leave it alone, but cannot clear one to empty. That is
/// the API's existing contract, recorded here rather than worked around.
class UnitEditSheet extends ConsumerStatefulWidget {
  const UnitEditSheet({super.key, required this.unit});

  final UnitNode unit;

  static const Key nameFieldKey = Key('unit-edit-name');
  static const Key codeFieldKey = Key('unit-edit-code');
  static const Key addressFieldKey = Key('unit-edit-address');
  static const Key leaderNameFieldKey = Key('unit-edit-leader-name');
  static const Key leaderPhoneFieldKey = Key('unit-edit-leader-phone');
  static const Key saveKey = Key('unit-edit-save');
  static const Key submitErrorKey = Key('unit-edit-error');

  @override
  ConsumerState<UnitEditSheet> createState() => _UnitEditSheetState();
}

class _UnitEditSheetState extends ConsumerState<UnitEditSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _code = TextEditingController();
  final TextEditingController _address = TextEditingController();
  final TextEditingController _leaderName = TextEditingController();
  final TextEditingController _leaderPhone = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _name.text = widget.unit.name;
    _code.text = widget.unit.code ?? '';
    _address.text = widget.unit.address ?? '';
    _leaderName.text = widget.unit.leaderName ?? '';
    _leaderPhone.text = widget.unit.leaderPhone ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _address.dispose();
    _leaderName.dispose();
    _leaderPhone.dispose();
    super.dispose();
  }

  String? _optional(TextEditingController controller) {
    final String value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = context.strings.get('unitNameRequired'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });

    final ApiClient api = ref.read(apiClientProvider);
    try {
      await api.orgUnitsControllerUpdate(
        id: widget.unit.id,
        body: UpdateOrgUnitDto(
          name: name,
          code: _optional(_code),
          address: _optional(_address),
          leaderName: _optional(_leaderName),
          leaderPhone: _optional(_leaderPhone),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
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
        top: 20,
        // Leave the sheet's end clear of the keyboard, same as the create form.
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      // Scrollable: five fields plus header and button overflow a small
      // phone's sheet height, and an overflowing sheet is unusable there.
      child: SingleChildScrollView(
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.edit_outlined, color: GoYeColors.navy),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.strings.get('editUnit'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.unit.name} · ${widget.unit.level}',
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            key: UnitEditSheet.nameFieldKey,
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: context.strings.get('unitName'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: UnitEditSheet.codeFieldKey,
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: context.strings.get('unitCode'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: UnitEditSheet.addressFieldKey,
            controller: _address,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: context.strings.get('address'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: UnitEditSheet.leaderNameFieldKey,
            controller: _leaderName,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: context.strings.get('leaderNameOptional'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: UnitEditSheet.leaderPhoneFieldKey,
            controller: _leaderPhone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: context.strings.get('leaderPhoneOptional'),
              hintText: '+2348012345678',
              border: const OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              key: UnitEditSheet.submitErrorKey,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: GoYeColors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                _error!,
                style: const TextStyle(color: GoYeColors.red),
              ),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            key: UnitEditSheet.saveKey,
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(context.strings.get('save')),
          ),
        ],
        ),
      ),
    );
  }
}

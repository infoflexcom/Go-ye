import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/language.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';
import '../units/units_screen.dart';
import 'converts_repository.dart';

/// The 60-second New Decision form (Master Spec Module B).
///
/// It works with no network at all: the record goes into the sync queue first
/// and the sheet closes immediately, because a soul-winner on a street corner
/// should not be watching a spinner. Consent is a hard gate — the API and the
/// database both refuse a convert without it.
class ConvertFormSheet extends ConsumerStatefulWidget {
  const ConvertFormSheet({super.key});

  static const Key nameFieldKey = Key('convert-form-name');
  static const Key phoneFieldKey = Key('convert-form-phone');
  static const Key addressFieldKey = Key('convert-form-address');
  static const Key consentKey = Key('convert-form-consent');
  static const Key saveKey = Key('convert-form-save');
  static const Key unitPickerKey = Key('convert-form-unit');
  static const Key nearestParishKey = Key('convert-form-nearest');
  static const Key errorKey = Key('convert-form-error');

  @override
  ConsumerState<ConvertFormSheet> createState() => _ConvertFormSheetState();
}

class _ConvertFormSheetState extends ConsumerState<ConvertFormSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _address = TextEditingController();
  bool _consent = false;
  bool _busy = false;
  String? _error;
  String? _language;
  DateTime _decisionDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    // Default to the caller's own unit: "every level can add converts directly
    // to its own unit". Admin, who has no unit, must pick one.
    _unitId = ref.read(sessionProvider).user?.orgUnitId;
  }

  String? _unitId;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  /// Nearest parish by the caller's own position in the tree.
  ///
  /// The spec asks for a suggestion, not a geocoder: the parishes in the
  /// caller's own subtree are exactly the ones they may assign, so the first one
  /// is offered and the user can change it. D-22 notes the intended upgrade to
  /// lat/lng once the app collects coordinates.
  String? nearestParish(List<UnitNode> units) {
    final List<UnitNode> parishes = units
        .where((UnitNode u) => u.level == 'parish')
        .toList();
    if (parishes.isEmpty) return null;
    final String? myPath = ref.read(sessionProvider).orgUnitPath;
    if (myPath == null) return parishes.first.id;
    parishes.sort((UnitNode a, UnitNode b) {
      final int aDepth = a.path.split('.').length;
      final int bDepth = b.path.split('.').length;
      // A parish nearest the caller's own level first.
      return (aDepth - myPath.split('.').length)
          .abs()
          .compareTo((bDepth - myPath.split('.').length).abs());
    });
    return parishes.first.id;
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = context.strings.get('enterFullName'));
      return;
    }
    if (!_consent) {
      setState(
        () => _error = context.strings.get('consentRequiredToStore'),
      );
      return;
    }
    final String? unitId = _unitId;
    if (unitId == null) {
      setState(() => _error = context.strings.get('chooseUnitForConvert'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(convertsRepositoryProvider)
          .create(
            fullName: name,
            ownerOrgUnitId: unitId,
            consentGiven: true,
            phone: _phone.text.trim(),
            address: _address.text.trim(),
            language: _language,
            decisionDate: _decisionDate,
          );
      ref.invalidate(convertsProvider);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final AsyncValue<List<UnitNode>> units = ref.watch(unitsProvider);
    final Strings strings = ref.watch(stringsProvider);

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
                const Icon(Icons.volunteer_activism, color: GoYeColors.red),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings.get('newDecision'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(strings.get('cancel')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: ConvertFormSheet.nameFieldKey,
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: strings.get('fullName'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: ConvertFormSheet.phoneFieldKey,
              controller: _phone,
              keyboardType: TextInputType.phone,
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
              ],
              decoration: InputDecoration(
                labelText: strings.get('phoneWhatsapp'),
                hintText: '+2348012345678',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: ConvertFormSheet.addressFieldKey,
              controller: _address,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: strings.get('addressHint'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<String>(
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
                    onChanged: (String? v) => setState(() => _language = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: _decisionDate,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) setState(() => _decisionDate = picked);
                    },
                    icon: const Icon(Icons.event_outlined, size: 18),
                    label: Text(formatDate(_decisionDate)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            units.when(
              loading: () => const LinearProgressIndicator(minHeight: 2),
              error: (Object _, StackTrace _) => const SizedBox.shrink(),
              data: (List<UnitNode> all) {
                final List<UnitNode> assignable = all
                    .where((UnitNode u) => u.level != 'country')
                    .toList();
                final String? suggested = nearestParish(all);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (all.isNotEmpty)
                      DropdownButtonFormField<String>(
                        key: ConvertFormSheet.unitPickerKey,
                        initialValue: _unitId != null &&
                                all.any((UnitNode u) => u.id == _unitId)
                            ? _unitId
                            : all.first.id,
                        decoration: InputDecoration(
                          labelText: strings.get('registeringIn'),
                          helperText: strings.get('everyLevelRegisters'),
                          border: const OutlineInputBorder(),
                        ),
                        items: all
                            .map(
                              (UnitNode u) => DropdownMenuItem<String>(
                                value: u.id,
                                child: Text(
                                  '${u.name} (${u.level})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (String? v) => setState(() => _unitId = v),
                      ),
                    if (suggested != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Row(
                        key: ConvertFormSheet.nearestParishKey,
                        children: <Widget>[
                          const Icon(
                            Icons.church_outlined,
                            size: 16,
                            color: GoYeColors.green,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${strings.get('nearestParish')}'
                              '${assignable.firstWhere(
                                (UnitNode u) => u.id == suggested,
                                orElse: () => all.first,
                              ).name}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: GoYeColors.green,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              key: ConvertFormSheet.consentKey,
              value: _consent,
              onChanged: (bool? v) => setState(() => _consent = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(
                // Who is agreeing and what for; the full legal wording lives in
                // the privacy sheet, which shows the version the API stores.
                strings.get('consentAgreement', <String, Object?>{
                  'name': session.user?.name ?? strings.get('thePerson'),
                }),
                style: const TextStyle(fontSize: 14),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  key: ConvertFormSheet.errorKey,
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
              ),
            FilledButton.icon(
              key: ConvertFormSheet.saveKey,
              onPressed: _busy ? null : _save,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(strings.get('saveDecision')),
            ),
          ],
        ),
      ),
    );
  }
}

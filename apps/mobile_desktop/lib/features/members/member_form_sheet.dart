import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/language.dart';
import '../../common/write_text.dart';
import '../../data/session.dart';
import '../../data/sync_providers.dart';
import '../../theme/app_theme.dart';
import '../units/units_screen.dart';
import 'members_repository.dart';

/// Add or edit a member of my unit.
///
/// The duplicate-phone check runs twice: here (against the local cache, so the
/// warning is instant and works offline) and in the API (so two devices adding
/// the same person still collide). It is a warning, never a block — families
/// share phones, and refusing the row would lose the member.
class MemberFormSheet extends ConsumerStatefulWidget {
  const MemberFormSheet({super.key, this.existing});

  final MemberRow? existing;

  static const Key nameKey = Key('member-form-name');
  static const Key phoneKey = Key('member-form-phone');
  static const Key departmentKey = Key('member-form-department');
  static const Key saveKey = Key('member-form-save');
  static const Key warningKey = Key('member-form-warning');
  static const Key errorKey = Key('member-form-error');

  @override
  ConsumerState<MemberFormSheet> createState() => _MemberFormSheetState();
}

class _MemberFormSheetState extends ConsumerState<MemberFormSheet> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.fullName ?? '',
  );
  late final TextEditingController _phone = TextEditingController(
    text: widget.existing?.phone ?? '',
  );
  late final TextEditingController _email = TextEditingController(
    text: widget.existing?.email ?? '',
  );
  late final TextEditingController _address = TextEditingController(
    text: widget.existing?.address ?? '',
  );
  late final TextEditingController _department = TextEditingController(
    text: widget.existing?.department ?? '',
  );
  String? _gender = 'female';
  String? _maritalStatus;
  String? _unitId;
  bool _busy = false;
  String? _error;
  String? _warning;

  @override
  void initState() {
    super.initState();
    _unitId = widget.existing?.orgUnitId ??
        ref.read(sessionProvider).user?.orgUnitId;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _department.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = context.strings.get('enterMemberName'));
      return;
    }
    final String? unitId = _unitId;
    if (unitId == null) {
      setState(() => _error = context.strings.get('chooseRegisterUnit'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _warning = null;
    });
    final MembersRepository repo = ref.read(membersRepositoryProvider);
    try {
      if (widget.existing == null) {
        final MemberSaveResult result = await repo.create(
          fullName: name,
          orgUnitId: unitId,
          phone: _phone.text.trim(),
          email: _email.text.trim(),
          gender: _gender,
          address: _address.text.trim(),
          maritalStatus: _maritalStatus,
          department: _department.text.trim(),
        );
        if (!mounted) return;
        ref.invalidate(membersProvider);
        if (result.duplicateWarning) {
          // Tell the user, but keep the member: they may be a spouse sharing a
          // phone, and the API has already recorded the warning.
          setState(() {
            _busy = false;
            _warning = context.strings.get('duplicateOnOther', <String, Object?>{
              'name': result.duplicatePhoneOf ?? '',
            });
          });
          return;
        }
        Navigator.of(context).pop(true);
        return;
      }

      final WriteReport report = await repo.update(
        widget.existing!,
        UpdateMemberDto(
          fullName: name,
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          email: _email.text.trim().isEmpty ? null : _email.text.trim(),
          gender: _gender,
          address: _address.text.trim().isEmpty ? null : _address.text.trim(),
          maritalStatus: _maritalStatus,
          department: _department.text.trim().isEmpty
              ? null
              : _department.text.trim(),
          // Phase 4.2: claim the version this form was filled from, so an edit
          // that overwrote someone else's is recorded rather than lost.
          version: widget.existing!.version,
        ),
      );
      if (!mounted) return;
      ref.invalidate(membersProvider);
      if (report.outcome == WriteOutcome.rejected) {
        // The server refused it (for example, the member is outside this leader's
        // subtree). Stay on the form so the person sees why and is not misled.
        setState(() {
          _busy = false;
          _error = refusalSentence(context.strings, report.rejection);
        });
        return;
      }
      if (report.outcome == WriteOutcome.queued) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(context.strings.get('savedOnPhone'))),
        );
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final AsyncValue<List<UnitNode>> units = ref.watch(unitsProvider);
    final bool editing = widget.existing != null;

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
                const Icon(Icons.person_add_alt, color: GoYeColors.green),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    editing
                        ? context.strings.get('editMember')
                        : context.strings.get('addMember'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(context.strings.get('cancel')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              key: MemberFormSheet.nameKey,
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: context.strings.get('fullName'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: MemberFormSheet.phoneKey,
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: context.strings.get('phone'),
                helperText: context.strings.get('duplicateWarns'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: MemberFormSheet.departmentKey,
              controller: _department,
              decoration: InputDecoration(
                labelText: context.strings.get('department'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _gender,
                    decoration: InputDecoration(
                      labelText: context.strings.get('gender'),
                      border: const OutlineInputBorder(),
                    ),
                    items: <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(
                        value: 'female',
                        child: Text(context.strings.get('female')),
                      ),
                      DropdownMenuItem<String>(
                        value: 'male',
                        child: Text(context.strings.get('male')),
                      ),
                    ],
                    onChanged: (String? v) => setState(() => _gender = v),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _maritalStatus,
                    decoration: InputDecoration(
                      labelText: context.strings.get('maritalStatus'),
                      border: const OutlineInputBorder(),
                    ),
                    items: <DropdownMenuItem<String>>[
                      DropdownMenuItem<String>(
                        value: 'single',
                        child: Text(context.strings.get('single')),
                      ),
                      DropdownMenuItem<String>(
                        value: 'married',
                        child: Text(context.strings.get('married')),
                      ),
                      DropdownMenuItem<String>(
                        value: 'widowed',
                        child: Text(context.strings.get('widowed')),
                      ),
                      DropdownMenuItem<String>(
                        value: 'divorced',
                        child: Text(context.strings.get('divorced')),
                      ),
                    ],
                    onChanged: (String? v) => setState(() => _maritalStatus = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: context.strings.get('emailOptional'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _address,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: context.strings.get('address'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (!editing)
              units.when(
                loading: () => const LinearProgressIndicator(minHeight: 2),
                error: (Object _, StackTrace _) => const SizedBox.shrink(),
                data: (List<UnitNode> all) {
                  if (all.isEmpty) return const SizedBox.shrink();
                  return DropdownButtonFormField<String>(
                    initialValue:
                        _unitId != null && all.any((UnitNode u) => u.id == _unitId)
                        ? _unitId
                        : all.first.id,
                    decoration: InputDecoration(
                      labelText: context.strings.get('registerIn'),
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
                  );
                },
              ),
            if (session.isAdmin)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  context.strings.get('adminAnywhere'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: GoYeColors.textMuted,
                  ),
                ),
              ),
            if (_warning != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Container(
                  key: MemberFormSheet.warningKey,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFB26A00).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _warning!,
                    style: const TextStyle(color: Color(0xFFB26A00)),
                  ),
                ),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  key: MemberFormSheet.errorKey,
                  _error!,
                  style: const TextStyle(color: GoYeColors.red),
                ),
              ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: MemberFormSheet.saveKey,
              onPressed: _busy ? null : _save,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(
                editing
                    ? context.strings.get('saveChanges')
                    : context.strings.get('addMember'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';
import 'units_screen.dart';

/// Create one unit — and, in the same flow, the account of the person who will
/// lead it. That two-in-one is what makes 3.1 usable: an area leader cannot ask
/// an Admin to create the parish pastor for them.
class UnitFormSheet extends ConsumerStatefulWidget {
  const UnitFormSheet({super.key, required this.parent, required this.session});

  final UnitNode? parent;
  final SessionState session;

  static const Key nameFieldKey = Key('unit-form-name');
  static const Key saveKey = Key('unit-form-save');
  static const Key leaderNameKey = Key('unit-form-leader-name');
  static const Key leaderPhoneKey = Key('unit-form-leader-phone');
  static const Key submitErrorKey = Key('unit-form-error');

  @override
  ConsumerState<UnitFormSheet> createState() => _UnitFormSheetState();
}

class _UnitFormSheetState extends ConsumerState<UnitFormSheet> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _leaderName = TextEditingController();
  final TextEditingController _leaderPhone = TextEditingController();
  bool _busy = false;
  String? _error;

  late final String? _level = widget.parent == null
      ? 'country'
      : SessionState.childLevelOf[widget.parent!.level];

  @override
  void dispose() {
    _name.dispose();
    _leaderName.dispose();
    _leaderPhone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String name = _name.text.trim();
    if (name.length < 2) {
      setState(() => _error = context.strings.get('unitNameRequired'));
      return;
    }
    final String? level = _level;
    if (level == null) {
      setState(() => _error = context.strings.get('parishHasNoBelow'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });

    final ApiClient api = ref.read(apiClientProvider);
    try {
      final ApiResponse<OrgUnitModel> created = await api
          .orgUnitsControllerCreate(
            body: CreateOrgUnitDto(
              level: level,
              name: name,
              parentId: widget.parent?.id,
              leaderName: _leaderName.text.trim().isEmpty
                  ? null
                  : _leaderName.text.trim(),
              leaderPhone: _leaderPhone.text.trim().isEmpty
                  ? null
                  : _leaderPhone.text.trim(),
            ),
          );

      // If a leader was named, create their account in the same slice and hand
      // them the unit. A failure here must not lose the unit: report it and let
      // the user retry the hand-over from the tree.
      final String leaderName = _leaderName.text.trim();
      final String leaderPhone = _leaderPhone.text.trim();
      if (leaderName.isNotEmpty && leaderPhone.isNotEmpty) {
        await _createLeader(api, created.data, leaderName, leaderPhone);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.statusCode == 403
              ? context.strings.get('onlyLevelBeneath')
              : context.strings.errorText(e);
        });
      }
    }
  }

  Future<void> _createLeader(
    ApiClient api,
    OrgUnitModel unit,
    String name,
    String phone,
  ) async {
    try {
      final ApiResponse<UserModel> leader = await api.usersControllerCreate(
        body: CreateUserDto(
          name: name,
          phone: phone,
          role: _roleForLevel(unit.level),
          orgUnitId: unit.id,
        ),
      );
      await api.orgUnitsControllerUpdate(
        id: unit.id,
        body: UpdateOrgUnitDto(leaderUserId: leader.data.id),
      );
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => _error = context.strings.get(
            'leaderAccountFailed',
            <String, Object?>{'error': context.strings.errorText(e)},
          ),
        );
      }
    }
  }

  static String _roleForLevel(String level) => switch (level) {
    'country' => 'COUNTRY_LEADER',
    'region' => 'REGION_LEADER',
    'province' => 'PROVINCE_LEADER',
    'zone' => 'ZONE_LEADER',
    'area' => 'AREA_LEADER',
    _ => 'PARISH_PASTOR_ADMIN',
  };

  @override
  Widget build(BuildContext context) {
    final SessionState session = widget.session;
    final String? level = _level;
    final bool canCreate = level != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                level == null ? Icons.block : Icons.add_location_alt_outlined,
                color: GoYeColors.navy,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  level == null
                      ? context.strings.get('nothingBeneathParish')
                      : context.strings.get(
                          'newLevel',
                          <String, Object?>{
                            'level':
                                '${level[0].toUpperCase()}${level.substring(1)}',
                          },
                        ),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ],
          ),
          if (widget.parent != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              context.strings.get(
                'underUnit',
                <String, Object?>{'name': widget.parent!.name},
              ),
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            key: UnitFormSheet.nameFieldKey,
            controller: _name,
            enabled: canCreate,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: context.strings.get('unitName'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: UnitFormSheet.leaderNameKey,
            controller: _leaderName,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: context.strings.get('leaderNameOptional'),
              helperText: context.strings.get('createsAccountAndUnit'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: UnitFormSheet.leaderPhoneKey,
            controller: _leaderPhone,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: context.strings.get('leaderPhoneOptional'),
              hintText: '+2348012345678',
              helperText: context.strings.get('signInWithCode'),
              border: const OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              key: UnitFormSheet.submitErrorKey,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: GoYeColors.red.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(_error!, style: const TextStyle(color: GoYeColors.red)),
            ),
          ],
          const SizedBox(height: 18),
          FilledButton(
            key: UnitFormSheet.saveKey,
            onPressed: (_busy || !canCreate) ? null : _save,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    session.isAdmin
                        ? context.strings.get('createUnit')
                        : context.strings.get('createUnderMyUnit'),
                  ),
          ),
        ],
      ),
    );
  }
}

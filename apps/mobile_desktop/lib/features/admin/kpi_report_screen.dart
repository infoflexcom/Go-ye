import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/ui_states.dart';
import '../../data/export_files.dart';
import '../../data/kpi_repository.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';
import '../dashboard/kpi_widgets.dart';

/// A figure as a person writes it: `31`, not `31.0`.
///
/// The API sends every number as a JSON number, which Dart reads as `double`.
/// Interpolated into a sentence that reads "31.0 opened", and a Directorate
/// report that says "31.0 tracts" is one nobody trusts with the other figures.
String _n(num value) => '${value.round()}';

/// 8.1 — the Directorate's quarterly and annual report.
///
/// One screen, two scopes decided by the API: Admin reads the Directorate
/// question ("how is the work going this quarter, country by country"); every
/// other signed-in user reads the same figures pinned to their own unit and
/// below. The screen never widens that scope itself — there is no country
/// filter for a unit report, because the server would ignore it anyway.
class KpiReportScreen extends ConsumerStatefulWidget {
  const KpiReportScreen({super.key});

  static const Key periodKey = Key('kpi-period');
  static const Key totalsKey = Key('kpi-totals');
  static const Key targetKey = Key('kpi-target');
  static const Key countriesKey = Key('kpi-countries');
  static const Key exportKey = Key('kpi-export');

  /// How a downloaded report is stored. Overridable so a widget test can prove
  /// the whole download path without a filesystem — the same reason the
  /// dashboard's export sheet exposes a writer, and the test binding has no
  /// `dart:io` channels.
  static Future<SavedExport> Function(String name, String content) writer =
      saveExport;

  /// The same seam for the PDF path, which is bytes rather than text. Two writers
  /// rather than one with a `dynamic` body: a test that hands a PDF to the text
  /// writer proves nothing about the real path, and this is the path that would
  /// corrupt a file silently.
  static Future<SavedExport> Function(String name, Uint8List bytes) byteWriter =
      saveExportBytes;

  @override
  ConsumerState<KpiReportScreen> createState() => _KpiReportScreenState();
}

class _KpiReportScreenState extends ConsumerState<KpiReportScreen> {
  /// Starts on the current quarter: opening a report screen and seeing last
  /// year's figures because the app defaulted to 1 January would be a small lie.
  late KpiPeriod _period = KpiPeriod.containing(DateTime.now());
  bool _exporting = false;
  String? _exported;
  String? _exportPath;
  String? _exportError;


  @override
  Widget build(BuildContext context) {
    final Strings strings = context.strings;
    final SessionState session = ref.watch(sessionProvider);
    // One watch: watching the same provider twice builds two subscriptions and
    // makes it possible for the export button to disagree with the body about
    // whether there is a report.
    final AsyncValue<KpiReportModel> async = ref.watch(
      kpiReportProvider(_period),
    );
    final KpiReportModel? report = async.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.get('kpiReport')),
        actions: <Widget>[
          IconButton(
            key: KpiReportScreen.exportKey,
            tooltip: strings.get('exportReport'),
            onPressed: report == null || _exporting ? null : _chooseFormatAndExport,
            icon: _exporting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.file_download_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(kpiReportProvider(_period));
          // Wait for the replacement future, so the spinner ends when the new
          // figures arrive rather than immediately.
          await ref.read(kpiReportProvider(_period).future);
        },
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _PeriodPicker(
                key: KpiReportScreen.periodKey,
                period: _period,
                onChanged: _setPeriod,
              ),
              const SizedBox(height: 12),
              if (_exported != null || _exportError != null)
                _ExportBanner(
                  message: _exportError ?? _exported!,
                  isError: _exportError != null,
                  path: _exportPath,
                  onDismiss: () => setState(() {
                    _exported = null;
                    _exportError = null;
                    _exportPath = null;
                  }),
                ),
              async.when(
                loading: () => SizedBox(
                  height: 200,
                  child: LoadingState(message: strings.get('counting')),
                ),
                error: (Object error, StackTrace _) => ErrorState(
                  message: error is ApiException
                      ? error.message
                      : strings.get('couldNotLoadReport'),
                  onRetry: () => ref.invalidate(kpiReportProvider(_period)),
                ),
                data: (KpiReportModel data) => _ReportBody(
                  report: data,
                  allowCountryFilter: session.isAdmin,
                  onCountry: (String? id) => setState(() {
                    _period = _period.inCountry(id);
                  }),
                  onTarget: () => _explainTargets(data),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The period selector lives in the state above; the picker is a separate
  /// widget so the two stay honest about who owns the choice.
  void _setPeriod(KpiPeriod next) {
    setState(() {
      // Only Admin narrowing survives a period change; a unit report has no
      // country to preserve, and carrying one would imply a wider scope.
      final bool isAdmin = ref.read(sessionProvider).isAdmin;
      _period = next.inCountry(isAdmin ? _period.countryId : null);
      _exported = null;
      _exportError = null;
    });
  }

  /// Ask which format, then download it.
  ///
  /// Three formats, and the sheet says what each is *for* rather than naming it
  /// twice: a Directorate meeting wants the PDF, a finance officer wants the
  /// spreadsheet. Naming the purpose is the difference between a menu and a
  /// puzzle.
  Future<void> _chooseFormatAndExport() async {
    final Strings t = context.strings;
    final String? format = await showModalBottomSheet<String>(
      context: context,
      builder: (BuildContext context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                t.get('chooseFormat'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ListTile(
              key: const Key('kpi-export-pdf'),
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: Text(t.get('formatPdfForMeeting')),
              onTap: () => Navigator.of(context).pop('pdf'),
            ),
            ListTile(
              key: const Key('kpi-export-csv'),
              leading: const Icon(Icons.table_chart_outlined),
              title: Text(t.get('formatCsvForNumbers')),
              onTap: () => Navigator.of(context).pop('csv'),
            ),
            ListTile(
              key: const Key('kpi-export-xlsx'),
              leading: const Icon(Icons.grid_on_outlined),
              title: Text(t.get('formatExcelForNumbers')),
              onTap: () => Navigator.of(context).pop('xlsx'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (format == null || !mounted) return;
    await _export(format);
  }

  Future<void> _export(String format) async {
    setState(() {
      _exporting = true;
      _exportError = null;
      _exported = null;
    });
    try {
      // Named after the period the *report* covers, not the one the picker is
      // on: a file called 2026-Q4 holding Q1's figures is a mis-filed record.
      final KpiReportModel report = ref.read(kpiReportProvider(_period)).value!;
      final String base = 'goye-kpi-${report.period.label.replaceAll(' ', '-')}';
      final SavedExport saved;
      if (format == 'pdf') {
        // Bytes, not text: the PDF path must never touch a UTF-8 decoder.
        final Uint8List bytes =
            await ref.read(kpiRepositoryProvider).exportPdf(_period);
        saved = await KpiReportScreen.byteWriter(
          exportFileName(base, extension: 'pdf'),
          bytes,
        );
      } else {
        final String body =
            await ref.read(kpiRepositoryProvider).export(_period, format: format);
        // The same default writer the dashboard export uses, so both exports land
        // in the same folder and behave identically on Windows, Android and iOS.
        saved = await KpiReportScreen.writer(
          exportFileName(base, extension: format == 'xlsx' ? 'xls' : 'csv'),
          body,
        );
      }
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exported = context.strings.get('reportSaved');
        _exportPath = saved.describe;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportError = context.strings.errorText(e);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _exporting = false;
        _exportError = context.strings.get(
          'couldNotSaveFile',
          <String, Object?>{'error': e},
        );
      });
    }
  }

  /// The four judged figures, named as the API names them. Listed explicitly
  /// because `KpiTargetsModel` is a generated class with four fields, not a map —
  /// and a `for` over a class is how a report screen silently drops a figure
  /// somebody added to the API.
  static List<MapEntry<String, KpiTargetModel>> _targetEntries(
    KpiTargetsModel t,
  ) => <MapEntry<String, KpiTargetModel>>[
    MapEntry<String, KpiTargetModel>('followupCompletionPct', t.followupCompletionPct),
    MapEntry<String, KpiTargetModel>('contactedWithin24hPct', t.contactedWithin24hPct),
    MapEntry<String, KpiTargetModel>('baptisedWithin6MonthsPct', t.baptisedWithin6MonthsPct),
    MapEntry<String, KpiTargetModel>('plantedWithin6MonthsPct', t.plantedWithin6MonthsPct),
  ];

  /// The figure's name as the report's own tiles write it, so the dialog and the
  /// tiles cannot drift into two names for one number.
  static String _targetLabel(Strings strings, String key) => switch (key) {
    'followupCompletionPct' => strings.get('followupCompletion'),
    'contactedWithin24hPct' => strings.get('contactedWithin24h'),
    'baptisedWithin6MonthsPct' => strings.get('baptisedWithin6m'),
    'plantedWithin6MonthsPct' => strings.get('plantedWithin6m'),
    _ => key,
  };

  void _explainTargets(KpiReportModel report) {
    final KpiTargetModel followup = report.targets.followupCompletionPct;
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(context.strings.get('targetsExplained')),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final MapEntry<String, KpiTargetModel> entry
                  in _targetEntries(report.targets))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${_targetLabel(context.strings, entry.key)}: '
                    '${entry.value.target == null ? context.strings.get('noTarget') : '${_n(entry.value.target!)}%'}'
                    '\n${entry.value.basis}',
                    style: const TextStyle(fontSize: 13),
                  ),
                ),
              Text(
                followup.met == true
                    ? context.strings.get('followupTargetMet')
                    : context.strings.get('followupTargetNotMet'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: followup.met == true ? GoYeColors.green : GoYeColors.red,
                ),
              ),
            ],
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.strings.get('close')),
          ),
        ],
      ),
    );
  }
}

/// Quarter and year buttons. Two rows, because "which quarter" and "which year"
/// are separate questions and a combined dropdown of twenty-four options is what
/// makes a report screen annoying.
class _PeriodPicker extends StatelessWidget {
  const _PeriodPicker({
    super.key,
    required this.period,
    required this.onChanged,
  });

  final KpiPeriod period;
  final ValueChanged<KpiPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final Strings strings = context.strings;
    final DateTime now = DateTime.now();
    final int year =
        int.tryParse(
          period.quarter?.split('-').first ?? period.year ?? '',
        ) ??
        now.year;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                strings.get('reportPeriod'),
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ),
            for (final int y in <int>[now.year - 1, now.year])
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ChoiceChip(
                  label: Text('$y'),
                  selected: year == y,
                  onSelected: (_) => onChanged(KpiPeriod.year('$y')),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          children: <Widget>[
            for (int q = 1; q <= 4; q++)
              ChoiceChip(
                label: Text('Q$q'),
                selected: period.quarter == '$year-Q$q',
                onSelected: (_) => onChanged(KpiPeriod.quarter('$year', q)),
              ),
          ],
        ),
      ],
    );
  }
}

class _ReportBody extends StatelessWidget {
  const _ReportBody({
    required this.report,
    required this.allowCountryFilter,
    required this.onCountry,
    required this.onTarget,
  });

  final KpiReportModel report;

  /// False for a unit-scoped report: the country list, when shown at all (a
  /// country leader's own country), is read-only context, not a filter.
  final bool allowCountryFilter;
  final ValueChanged<String?> onCountry;
  final VoidCallback onTarget;

  @override
  Widget build(BuildContext context) {
    final Strings strings = context.strings;
    final KpiTotalsModel t = report.totals;
    final KpiTargetModel followup = report.targets.followupCompletionPct;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '${report.period.label}'
          // A country leader's unit IS the country, and the API names both:
          // print the name once, not "Nigeria · Nigeria".
          '${report.countryName == null || report.countryName == report.unitName ? '' : ' · ${report.countryName}'}'
          '${report.unitName == null ? '' : ' · ${report.unitName}'}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (report.unitLevel != null)
          Text(
            strings.get(
              'ownAndBelow',
              <String, Object?>{'level': report.unitLevel},
            ),
            style: Theme.of(context).textTheme.labelMedium,
          ),
        if (allowCountryFilter && report.countryName != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => onCountry(null),
              icon: const Icon(Icons.public, size: 16),
              label: Text(strings.get('allCountries')),
            ),
          ),
        const SizedBox(height: 8),
        KpiGrid(
          key: KpiReportScreen.totalsKey,
          tiles: <Widget>[
            KpiTile(
              label: strings.get('decisions'),
              value: t.decisions,
              icon: Icons.volunteer_activism_outlined,
              note: strings.get('noteDecisionsInPeriod'),
            ),
            KpiTile(
              label: strings.get('tractsShared'),
              value: t.tractsShared,
              icon: Icons.menu_book_outlined,
              note: strings.get(
                'noteTractsOpened',
                <String, Object?>{'opened': _n(t.tractsOpened)},
              ),
            ),
            KpiTile(
              label: strings.get('contactedWithin24h'),
              value: t.contactedWithin24hPct,
              suffix: '%',
              icon: Icons.phone_in_talk_outlined,
              note: strings.get('noteContactedWindow'),
            ),
            KpiTile(
              label: strings.get('followupCompletion'),
              value: t.followupCompletionPct,
              suffix: '%',
              color: followup.met == true ? GoYeColors.green : GoYeColors.red,
              icon: Icons.checklist_outlined,
              // The target is drawn on the tile, not left in a legend: a
              // percentage with no reference point is a number, not a result.
              note: followup.target == null
                  ? strings.get('noTarget')
                  : strings.get(
                      'noteTarget',
                      <String, Object?>{'target': _n(followup.target!)},
                    ),
            ),
            KpiTile(
              label: strings.get('baptisedWithin6m'),
              value: t.baptisedWithin6MonthsPct,
              suffix: '%',
              icon: Icons.water_drop_outlined,
              note: strings.get('noteSixMonthWindow'),
            ),
            KpiTile(
              label: strings.get('plantedWithin6m'),
              value: t.plantedWithin6MonthsPct,
              suffix: '%',
              icon: Icons.church_outlined,
              note: strings.get('noteSixMonthWindow'),
            ),
            KpiTile(
              label: strings.get('neglectedConverts'),
              value: t.neglectedConverts,
              color: t.neglectedConverts > 0 ? GoYeColors.red : GoYeColors.green,
              icon: Icons.warning_amber_outlined,
              note: strings.get('noteNeglected'),
            ),
            KpiTile(
              label: strings.get('activeSoulWinners'),
              value: t.activeSoulWinners,
              icon: Icons.people_outline,
              note: strings.get('noteActiveSoulWinners'),
            ),
            KpiTile(
              label: strings.get('parishesOnboarded'),
              value: t.parishesOnboarded,
              icon: Icons.location_city_outlined,
              note: strings.get(
                'noteParishesTotal',
                <String, Object?>{'total': _n(t.parishesTotal)},
              ),
            ),
            KpiTile(
              label: strings.get('totalConverts'),
              value: t.totalConverts,
              icon: Icons.groups_outlined,
              note: strings.get('noteRolledUp'),
            ),
            KpiTile(
              label: strings.get('totalMembers'),
              value: t.totalMembers,
              icon: Icons.people_alt_outlined,
              note: strings.get('noteRolledUp'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        // The country section is Admin's comparison view. A unit report below
        // country level has no countries to compare, and showing an empty
        // "by country" table under a unit's own totals would read as missing
        // data rather than as a scope. The targets button stays either way.
        if (allowCountryFilter || report.countries.isNotEmpty) ...<Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  strings.get('byCountryAndRegion'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                key: KpiReportScreen.targetKey,
                onPressed: onTarget,
                child: Text(strings.get('targetsExplained')),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _CountryTable(
            key: KpiReportScreen.countriesKey,
            countries: report.countries,
            allowCountryFilter: allowCountryFilter,
            onCountry: onCountry,
          ),
        ] else
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: KpiReportScreen.targetKey,
              onPressed: onTarget,
              child: Text(strings.get('targetsExplained')),
            ),
          ),
        const SizedBox(height: 24),
        Center(
          child: Text(
            strings.get(
              'generatedAt',
              <String, Object?>{'when': report.generatedAt},
            ),
            style: const TextStyle(fontSize: 12, color: GoYeColors.textMuted),
          ),
        ),
      ],
    );
  }
}

/// Countries, with their regions beneath. A card per country rather than one
/// long table: a phone cannot show eleven figures across, and the Directorate
/// reads one country at a time anyway.
class _CountryTable extends StatelessWidget {
  const _CountryTable({
    super.key,
    required this.countries,
    required this.onCountry,
    this.allowCountryFilter = true,
  });

  final List<CountryKpiModel> countries;
  final ValueChanged<String?> onCountry;

  /// Whether a country row may narrow the report. Only Admin narrows; a
  /// country leader already sees exactly their own country, so the affordance
  /// would promise a choice the API rightly refuses to honour.
  final bool allowCountryFilter;

  @override
  Widget build(BuildContext context) {
    final Strings strings = context.strings;
    if (countries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          strings.get('noDataForPeriod'),
          style: const TextStyle(color: GoYeColors.textMuted),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (final CountryKpiModel country in countries)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ExpansionTile(
              title: Text(country.countryName),
              subtitle: Text(
                strings.get('countrySummary', <String, Object?>{
                  'decisions': _n(country.decisions),
                  'converts': _n(country.totalConverts),
                }),
                style: const TextStyle(fontSize: 12),
              ),
              trailing: allowCountryFilter
                  ? IconButton(
                      tooltip: strings.get('countryOnly'),
                      icon: const Icon(Icons.filter_alt_outlined, size: 18),
                      onPressed: () => onCountry(country.countryId),
                    )
                  : null,
              children: <Widget>[
                for (final RegionKpiModel region in country.regions)
                  ListTile(
                    dense: true,
                    // The country's own registrations come back as a row whose
                    // id is the country's. It has no provinces of its own.
                    title: Text(
                      region.regionId == country.countryId
                          ? strings.get('registeredAtCountry')
                          : region.regionName,
                    ),
                    subtitle: Text(
                      region.regionId == country.countryId
                          ? strings.get('directSummary', <String, Object?>{
                              'decisions': _n(region.decisions),
                              'converts': _n(region.totalConverts),
                            })
                          : strings.get('regionSummary', <String, Object?>{
                              'decisions': _n(region.decisions),
                              'converts': _n(region.totalConverts),
                              'provinces': _n(region.provinces),
                            }),
                    ),
                  ),
                if (country.regions.isEmpty)
                  ListTile(
                    dense: true,
                    title: Text(
                      strings.get('noRegions'),
                      style: const TextStyle(color: GoYeColors.textMuted),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ExportBanner extends StatelessWidget {
  const _ExportBanner({
    required this.message,
    required this.isError,
    required this.path,
    required this.onDismiss,
  });

  final String message;
  final bool isError;
  final String? path;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: (isError ? GoYeColors.red : GoYeColors.green).withValues(
          alpha: 0.08,
        ),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: (isError ? GoYeColors.red : GoYeColors.green).withValues(
            alpha: 0.3,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: isError ? GoYeColors.red : GoYeColors.green,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(message, style: const TextStyle(fontSize: 13)),
                if (path != null) ...<Widget>[
                  SelectableText(
                    path!,
                    style: const TextStyle(
                      fontSize: 11,
                      color: GoYeColors.textMuted,
                    ),
                  ),
                  // Same affordance as the dashboard export: the path is shown
                  // and the folder can be opened, because an export the user
                  // cannot find has not really been delivered.
                  TextButton.icon(
                    onPressed: () => revealInFolder(path!),
                    icon: const Icon(Icons.folder_open, size: 16),
                    label: Text(context.strings.get('showInFolder')),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 16),
            tooltip: context.strings.get('close'),
          ),
        ],
      ),
    );
  }
}

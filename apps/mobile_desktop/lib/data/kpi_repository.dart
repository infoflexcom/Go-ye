import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import 'session.dart';

/// The period a report covers, and the one country it is narrowed to.
///
/// A value rather than three loose strings so a provider can key on it: watching
/// "the report for 2026 Q1" and asking for "2026 Q2" must be two different
/// requests, not one that silently keeps showing the first answer.
class KpiPeriod {
  /// A calendar quarter, `2026 Q1`.
  const KpiPeriod.quarter(String year, int quarter)
    : quarter = '$year-Q$quarter',
      year = null,
      from = null,
      to = null,
      countryId = null;

  /// A calendar year, `2026`.
  const KpiPeriod.year(String yearValue)
    : quarter = null,
      year = yearValue,
      from = null,
      to = null,
      countryId = null;

  /// The quarter [now] falls in — what the report screen opens on.
  ///
  /// Takes the date rather than reading the clock, so the rule ("April is Q2")
  /// can be tested on any date instead of only on the day the test runs.
  factory KpiPeriod.containing(DateTime now) =>
      KpiPeriod.quarter('${now.year}', ((now.month - 1) ~/ 3) + 1);

  final String? quarter;
  final String? year;
  final String? countryId;

  /// An explicit window. Not offered on screen (the Directorate asks for
  /// quarters and years), but the repository supports it so a later date picker
  /// does not need a new request path.
  final String? from;
  final String? to;

  /// The same period, narrowed to one country — or to all of them.
  KpiPeriod inCountry(String? countryId) => KpiPeriod._raw(
    quarter: quarter,
    year: year,
    from: from,
    to: to,
    countryId: countryId,
  );

  const KpiPeriod._raw({
    this.quarter,
    this.year,
    this.from,
    this.to,
    this.countryId,
  });

  /// What the period is called on screen — "2026 Q1", "2026".
  String get label => quarter ?? year ?? '';

  /// The query the API expects. One of the three period forms, never a mix.
  Map<String, String?> get query => <String, String?>{
    'quarter': quarter,
    'year': year,
    'from': from,
    'to': to,
    'countryId': countryId,
  };

  /// Equality over every field: a provider keyed on this must re-fetch when the
  /// country changes as surely as when the quarter does.
  @override
  bool operator ==(Object other) =>
      other is KpiPeriod &&
      other.quarter == quarter &&
      other.year == year &&
      other.from == from &&
      other.to == to &&
      other.countryId == countryId;

  @override
  int get hashCode => Object.hash(quarter, year, from, to, countryId);

  @override
  String toString() => 'KpiPeriod($label${countryId == null ? '' : ', $countryId'})';
}

/// Reads the Directorate's KPI report, and writes its export to disk.
///
/// Thin on purpose: the generated client already speaks the API's shape, and a
/// second translation layer would be another place for a figure to arrive under
/// the wrong name. What this adds is the period value above and the download of
/// a body that is deliberately not JSON.
class KpiRepository {
  const KpiRepository(this._api);

  final ApiClient _api;

  Future<KpiReportModel> report(KpiPeriod period) async {
    final ApiResponse<KpiReportModel> res = await _api.kpisControllerReport(
      quarter: period.quarter,
      year: period.year,
      from: period.from,
      to: period.to,
      countryId: period.countryId,
    );
    return res.data;
  }

  /// The same report as a file body. `format` is `csv` or `xlsx`.
  ///
  /// Uses `downloadText` rather than the generated operation because the
  /// generated layer decodes JSON by contract and this response is not JSON.
  Future<String> export(KpiPeriod period, {String format = 'csv'}) {
    return _api.downloadText(
      '/kpis/report/export',
      query: <String, String?>{...period.query, 'format': format},
    );
  }

  /// The same report as a PDF, returned as bytes.
  ///
  /// `downloadBytes`, not `downloadText`: the text path decodes UTF-8 and a PDF is
  /// not text. The two methods differ by one line and by producing a file that
  /// opens — the failure mode of getting this wrong is a blank page, not an error.
  Future<Uint8List> exportPdf(KpiPeriod period) {
    return _api.downloadBytes(
      '/kpis/report/export',
      query: <String, String?>{...period.query, 'format': 'pdf'},
    );
  }
}

final Provider<KpiRepository> kpiRepositoryProvider = Provider<KpiRepository>(
  (Ref ref) => KpiRepository(ref.watch(apiClientProvider)),
);

/// The report for one period. Invalidate it to refresh.
///
/// Family-keyed on [KpiPeriod], so a different period is a different provider —
/// the screen never has to clear a stale answer by hand. `watch` on the
/// repository is a `Provider` read, so this does not re-fetch on a rebuild; only
/// a new period or an explicit invalidation does.
final kpiReportProvider = FutureProvider.family<KpiReportModel, KpiPeriod>((
      Ref ref,
      KpiPeriod period,
    ) async {
      return ref.watch(kpiRepositoryProvider).report(period);
    });

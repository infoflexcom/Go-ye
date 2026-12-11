import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../common/language.dart';
import '../../data/session.dart';

/// The part of the clipboard this repository needs.
///
/// Behind a seam because a widget test has no platform channels: the real
/// `Clipboard.setData` never answers on the test binding, which left the share
/// flow hanging before the confirmation SnackBar could be shown.
abstract class ClipboardWriter {
  Future<void> write(String text);
}

/// The platform clipboard.
class SystemClipboardWriter implements ClipboardWriter {
  const SystemClipboardWriter();

  @override
  Future<void> write(String text) => Clipboard.setData(ClipboardData(text: text));
}

/// A writer that keeps the text in memory. Used by tests.
class MemoryClipboardWriter implements ClipboardWriter {
  MemoryClipboardWriter([this.last]);

  String? last;

  @override
  Future<void> write(String text) async => last = text;
}

final Provider<ClipboardWriter> clipboardWriterProvider =
    Provider<ClipboardWriter>((Ref ref) => const SystemClipboardWriter());

/// 3.6 — the tract library and its share analytics.
///
/// Publishing is Admin-only (the API enforces it; the UI simply does not offer
/// it, because a greyed-out CMS button in a soul-winner's app is noise).
class TractsRepository {
  TractsRepository(this._ref);

  final Ref _ref;

  ApiClient get _api => _ref.read(apiClientProvider);

  Future<List<TractModel>> library({String? language}) async {
    final ApiResponse<List<TractModel>> res = await _api.tractsControllerList(
      language: (language == null || language.isEmpty) ? null : language,
    );
    return res.data;
  }

  /// Admin CMS view: drafts included.
  Future<List<TractModel>> all() async {
    final ApiResponse<List<TractModel>> res = await _api
        .tractsControllerListAll();
    return res.data;
  }

  Future<TractModel> create({
    required String title,
    required String language,
    required String kind,
    String? body,
    String? mediaUrl,
    bool publish = false,
  }) async {
    final ApiResponse<TractModel> res = await _api.tractsControllerCreate(
      body: CreateTractDto(
        title: title,
        language: language,
        kind: kind,
        body: body,
        mediaUrl: mediaUrl,
        isPublished: publish,
      ),
    );
    return res.data;
  }

  Future<TractModel> publish(String id) async {
    final ApiResponse<TractModel> res = await _api.tractsControllerPublish(
      id: id,
    );
    return res.data;
  }

  /// Creates a unique, trackable link. The open is recorded by `/t/{token}`.
  Future<TractShareModel> share(
    String id, {
    required String channel,
    String? orgUnitId,
    String? baseUrl,
  }) async {
    final ApiResponse<TractShareModel> res = await _api.tractsControllerShare(
      id: id,
      body: ShareTractDto(
        channel: channel,
        orgUnitId: orgUnitId,
        baseUrl: baseUrl,
      ),
    );
    return res.data;
  }

  Future<List<TractShareModel>> shares() async {
    final ApiResponse<List<TractShareModel>> res = await _api
        .tractsControllerShares();
    return res.data;
  }

  Future<TractAnalyticsModel> analytics() async {
    final ApiResponse<TractAnalyticsModel> res = await _api
        .tractsControllerAnalytics();
    return res.data;
  }

  /// A message to paste into WhatsApp or an SMS. The link is the trackable one,
  /// so every share can be attributed back to the sharer's unit.
  String shareMessage(TractModel tract, String link) =>
      '${tract.title}\n\n$link\n\n— shared from Go-Ye';
}

/// Language filter for the library; null means "every language".
class TractLanguageFilter extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? code) => state = code;
}

final NotifierProvider<TractLanguageFilter, String?> tractLanguageProvider =
    NotifierProvider<TractLanguageFilter, String?>(TractLanguageFilter.new);

final Provider<TractsRepository> tractsRepositoryProvider =
    Provider<TractsRepository>(TractsRepository.new);

/// Published library, filtered by language.
// ignore: unnecessary_underscores
final FutureProvider<List<TractModel>> tractsProvider =
    FutureProvider<List<TractModel>>((Ref ref) async {
      final String? language = ref.watch(tractLanguageProvider);
      return ref.watch(tractsRepositoryProvider).library(language: language);
    });

/// Admin CMS list (drafts included). Only Admin screens watch this.
// ignore: unnecessary_underscores
final FutureProvider<List<TractModel>> allTractsProvider =
    FutureProvider<List<TractModel>>((Ref ref) async {
      return ref.watch(tractsRepositoryProvider).all();
    });

// ignore: unnecessary_underscores
final FutureProvider<TractAnalyticsModel> tractAnalyticsProvider =
    FutureProvider<TractAnalyticsModel>((Ref ref) async {
      return ref.watch(tractsRepositoryProvider).analytics();
    });

/// A shareable language label, reusing the app's own language enum so the filter
/// chips and the convert form can never disagree about the codes.
List<GoYeLanguage> get tractLanguages => GoYeLanguage.values;

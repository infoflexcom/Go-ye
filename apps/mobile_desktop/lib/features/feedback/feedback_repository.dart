import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../data/session.dart';

/// The message states, in the order the inbox reads them.
///
/// A plain enum over the API's own strings, so a typo is a compile error rather
/// than a filter that silently matches nothing.
enum FeedbackState {
  // Not `new`: a Dart reserved word, which the enum would have had to escape at
  // every use site.
  fresh('new'),
  inProgress('in_progress'),
  answered('answered'),
  closed('closed');

  const FeedbackState(this.wire);

  /// The value the API and the database use.
  final String wire;

  static FeedbackState? fromWire(String? wire) {
    for (final FeedbackState s in FeedbackState.values) {
      if (s.wire == wire) return s;
    }
    return null;
  }
}

/// The categories a message can be filed under (mirrors the API's list).
enum FeedbackCategory {
  bug('bug'),
  question('question'),
  praise('praise'),
  complaint('complaint'),
  other('other');

  const FeedbackCategory(this.wire);
  final String wire;
}

/// 8.3 — feedback and the feature-request log.
///
/// Thin over the generated client, like every other repository here: the client
/// already knows the shapes, and a second translation layer is another place for
/// a field to arrive under the wrong name.
///
/// The one thing this adds is [FeedbackState], because the screens filter by
/// state and a raw string cannot be exhaustively checked.
class FeedbackRepository {
  const FeedbackRepository(this._api);

  final ApiClient _api;

  /// Sends a message. The author fields are the API's business — it copies them
  /// from the token — so nothing here names the sender.
  Future<FeedbackModel> send({
    required FeedbackCategory category,
    required String body,
    String? screen,
    String? appVersion,
  }) async {
    final ApiResponse<FeedbackModel> res = await _api.feedbackControllerCreate(
      body: CreateFeedbackDto(
        category: category.wire,
        body: body,
        screen: screen,
        appVersion: appVersion,
      ),
    );
    return res.data;
  }

  Future<List<FeedbackModel>> mine() async {
    final ApiResponse<List<FeedbackModel>> res =
        await _api.feedbackControllerMine();
    return res.data;
  }

  /// The Admin inbox. `state` narrows to one; null is everything.
  Future<FeedbackInboxModel> inbox({FeedbackState? state, double? limit}) async {
    final ApiResponse<FeedbackInboxModel> res = await _api
        .feedbackControllerInbox(status: state?.wire, limit: limit);
    return res.data;
  }

  /// Records what Admin did about a message.
  Future<FeedbackModel> update({
    required String id,
    FeedbackState? state,
    String? adminNote,
  }) async {
    final ApiResponse<FeedbackModel> res = await _api.feedbackControllerUpdate(
      id: id,
      body: UpdateFeedbackDto(status: state?.wire, adminNote: adminNote),
    );
    return res.data;
  }

  Future<List<FeatureRequestModel>> features() async {
    final ApiResponse<List<FeatureRequestModel>> res =
        await _api.featureRequestControllerList();
    return res.data;
  }

  Future<FeatureRequestModel> propose({
    required String title,
    String? detail,
  }) async {
    final ApiResponse<FeatureRequestModel> res = await _api
        .featureRequestControllerCreate(
          body: CreateFeatureDto(title: title, detail: detail),
        );
    return res.data;
  }

  /// Votes, or takes the vote back. Both are idempotent on the server.
  Future<FeatureRequestModel> vote(String id, {bool forIt = true}) async {
    final ApiResponse<FeatureRequestModel> res = forIt
        ? await _api.featureRequestControllerVote(id: id)
        : await _api.featureRequestControllerUnvote(id: id);
    return res.data;
  }
}

final Provider<FeedbackRepository> feedbackRepositoryProvider =
    Provider<FeedbackRepository>(
      (Ref ref) => FeedbackRepository(ref.watch(apiClientProvider)),
    );

/// The caller's own messages, newest first.
final FutureProvider<List<FeedbackModel>> myFeedbackProvider =
    FutureProvider<List<FeedbackModel>>(
      (Ref ref) => ref.watch(feedbackRepositoryProvider).mine(),
    );

/// The Admin inbox, keyed on the state filter so a different filter is a
/// different request rather than a stale list under a new heading.
///
/// The type is inferred, not annotated: riverpod 3 removed the
/// `FutureProviderFamily` class this used to be declared as, and naming it is a
/// compile error (the same one that cost a CI cycle in 8.1).
final adminInboxProvider = FutureProvider.family<FeedbackInboxModel, FeedbackState?>(
  (Ref ref, FeedbackState? state) =>
      ref.watch(feedbackRepositoryProvider).inbox(state: state),
);

/// The feature-request log. Public to every signed-in user by design: an idea
/// nobody can see gathers no support.
final FutureProvider<List<FeatureRequestModel>> featureRequestsProvider =
    FutureProvider<List<FeatureRequestModel>>(
      (Ref ref) => ref.watch(feedbackRepositoryProvider).features(),
    );

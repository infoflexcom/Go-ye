import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/local_store.dart';
import '../../data/session.dart';

/// Whether this user has already been shown their role's tour.
///
/// Stored per user id, not per device: two leaders share a phone in a parish
/// office, and the second one should still see the tour. Stored in the encrypted
/// local store like every other preference, and cleared with it on sign-out —
/// `MemoryLocalStore` and `EncryptedLocalStore` both live behind [LocalStore].
class TourSeenController extends Notifier<Set<String>> {
  static const String _key = 'tour_seen_user_ids';

  /// The current user's id, or null when signed out.
  String? get _userId => ref.read(sessionProvider).user?.id;

  @override
  Set<String> build() => <String>{};

  /// Reads the persisted set. Called once after sign-in.
  Future<void> load() async {
    final LocalStore store = ref.read(localStoreProvider);
    await store.open();
    final Object? saved = await store.read(_key);
    if (saved is List) {
      state = saved.whereType<String>().toSet();
    }
  }

  bool seenFor(String? userId) =>
      userId != null && state.contains(userId);

  /// True when the signed-in user has not yet seen a tour.
  bool get shouldOfferTour {
    final String? id = _userId;
    if (id == null) return false;
    return !state.contains(id);
  }

  /// Marks the tour as seen for the signed-in user.
  ///
  /// Written even when the user closes the tour on its first step: being asked
  /// again tomorrow is the behaviour that makes people delete an app.
  Future<void> markSeen() async {
    final String? id = _userId;
    if (id == null) return;
    state = <String>{...state, id};
    await ref.read(localStoreProvider).write(_key, state.toList());
  }

  /// For a "show me the tour again" button on the help screen.
  Future<void> reset() async {
    final String? id = _userId;
    if (id == null) return;
    state = <String>{...state}..remove(id);
    await ref.read(localStoreProvider).write(_key, state.toList());
  }
}

final NotifierProvider<TourSeenController, Set<String>> tourSeenProvider =
    NotifierProvider<TourSeenController, Set<String>>(TourSeenController.new);

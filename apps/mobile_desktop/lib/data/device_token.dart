import 'package:goye_api/goye_api.dart';

import 'local_store.dart';

/// The push token this phone registered, and whose it is.
///
/// Kept on the device so sign-out knows what to remove from the server. The user
/// id is stored with it: a token is only removable by the user it belongs to
/// (row-level security on `device_tokens`), so the owner is part of the record.
class StoredDeviceToken {
  const StoredDeviceToken({
    required this.token,
    required this.platform,
    required this.userId,
  });

  static const String storeKey = 'device_token';

  final String token;
  final String platform;
  final String userId;

  Map<String, Object?> toJson() => <String, Object?>{
    'token': token,
    'platform': platform,
    'userId': userId,
  };

  static StoredDeviceToken? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final Object? token = raw['token'];
    final Object? platform = raw['platform'];
    final Object? userId = raw['userId'];
    if (token is! String || platform is! String || userId is! String) {
      return null;
    }
    return StoredDeviceToken(token: token, platform: platform, userId: userId);
  }
}

/// Reads this phone's stored token, or null when it has none.
Future<StoredDeviceToken?> readStoredDeviceToken(LocalStore store) async {
  await store.open();
  return StoredDeviceToken.fromJson(await store.read(StoredDeviceToken.storeKey));
}

/// Keeps the token on the device after the server has accepted it.
Future<void> rememberDeviceToken(
  LocalStore store,
  StoredDeviceToken token,
) async {
  await store.open();
  await store.write(StoredDeviceToken.storeKey, token.toJson());
}

/// Removes this phone's token from the server, then from the device.
///
/// Returns true when the server no longer holds the token (removed now, or
/// already gone). Returns false when the server could not be reached or refused,
/// and then the local record is kept so the removal can be retried. Must be
/// called while the owner is still signed in, because the server only lets a
/// user delete their own token.
Future<bool> removeDeviceToken({
  required ApiClient api,
  required LocalStore store,
}) async {
  final StoredDeviceToken? stored = await readStoredDeviceToken(store);
  if (stored == null) return true;
  try {
    await api.notificationsControllerUnregister(token: stored.token);
  } on ApiException catch (e) {
    // 404: the server has no such token any more, which is the result wanted.
    if (e.statusCode != 404) return false;
  }
  await store.open();
  await store.remove(StoredDeviceToken.storeKey);
  return true;
}

/// Drops a token that belongs to someone other than [currentUserId].
///
/// Called when a different person signs in on the phone. The device-side record
/// is removed so it cannot be used to act for the previous person. The server
/// row can only be removed by its owner, so this does not touch it: that case is
/// covered by the sign-out rule, and the gap is listed in OWNER_ACTIONS.
Future<void> forgetOtherUsersToken(
  LocalStore store, {
  required String currentUserId,
}) async {
  final StoredDeviceToken? stored = await readStoredDeviceToken(store);
  if (stored == null || stored.userId == currentUserId) return;
  await store.open();
  await store.remove(StoredDeviceToken.storeKey);
}

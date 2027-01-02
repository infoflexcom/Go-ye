import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../../data/device_token.dart';
import '../../data/session.dart';

/// Where this install's push token comes from.
///
/// The push service (Firebase Cloud Messaging) gives each install a token. This
/// build has no push SDK and no Firebase project, so the default source has no
/// token and nothing is registered. When credentials are added, a source that
/// returns the real token is the only thing to plug in: the registration below is
/// already written and tested against the API's `/notifications/devices`.
abstract class PushTokenSource {
  /// The token for this install, or null when push is not available here.
  Future<String?> currentToken();
}

/// No push service is wired into this build.
class NoPushToken implements PushTokenSource {
  const NoPushToken();

  @override
  Future<String?> currentToken() async => null;
}

final Provider<PushTokenSource> pushTokenSourceProvider =
    Provider<PushTokenSource>((Ref ref) => const NoPushToken());

/// The platform name the API keeps with the token, or null where push is not used.
String? devicePlatform() {
  if (kIsWeb) return null;
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      return 'android';
    case TargetPlatform.iOS:
      return 'ios';
    case TargetPlatform.windows:
      return 'windows';
    default:
      return null;
  }
}

/// Registers this install for push once someone is signed in and a token exists.
///
/// Returns true when the token was registered. A missing token is not an error.
/// If the token was last held by another person on this phone, the server moves
/// it to the signed-in person (outcome `taken_over`), and the phone's record is
/// rewritten with the new owner. Sign-out removes it again.
final FutureProvider<bool> deviceRegistrationProvider = FutureProvider<bool>((
  Ref ref,
) async {
  final SessionState session = ref.watch(sessionProvider);
  if (!session.isSignedIn) return false;
  final String? platform = devicePlatform();
  if (platform == null) return false;
  final String? token = await ref.read(pushTokenSourceProvider).currentToken();
  if (token == null || token.isEmpty) return false;
  await ref
      .read(apiClientProvider)
      .notificationsControllerRegister(
        body: RegisterDeviceDto(token: token, platform: platform),
      );
  // Kept on the phone, with its owner, so sign-out can remove it from the server.
  await rememberDeviceToken(
    ref.read(localStoreProvider),
    StoredDeviceToken(
      token: token,
      platform: platform,
      userId: session.user?.id ?? '',
    ),
  );
  return true;
});

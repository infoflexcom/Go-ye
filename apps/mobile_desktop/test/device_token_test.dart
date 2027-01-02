import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:goye/data/device_token.dart';
import 'package:goye/data/local_store.dart';
import 'package:goye/data/session.dart';
import 'package:goye/features/notifications/device_registration.dart';
import 'package:goye_api/goye_api.dart';

import 'support/fake_api.dart';

/// Slice 4 — this phone's push token is removed from the server, and from the
/// device, on sign-out. A shared phone must not keep sending one person's
/// notifications after they have signed out.
const StoredDeviceToken _stored = StoredDeviceToken(
  token: 'tok-1',
  platform: 'android',
  userId: 'user-1',
);

Future<MemoryLocalStore> _storeWith(StoredDeviceToken? token) async {
  final MemoryLocalStore store = MemoryLocalStore();
  await store.open();
  if (token != null) await rememberDeviceToken(store, token);
  return store;
}

/// A push token source that returns a fixed token, standing in for FCM.
class _FixedToken implements PushTokenSource {
  const _FixedToken(this.token);
  final String? token;

  @override
  Future<String?> currentToken() async => token;
}

ApiClient _api(FakeTransport transport) =>
    ApiClient(baseUrl: 'http://fake', transport: transport)
      ..bearerToken = 'token';

ProviderContainer _container(FakeTransport transport, MemoryLocalStore store) {
  final ProviderContainer container = ProviderContainer(
    overrides: [
      sessionProvider.overrideWith(() => FixedSession(testSession())),
      localStoreProvider.overrideWithValue(store),
      apiClientProvider.overrideWith((Ref ref) => _api(transport)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('removeDeviceToken (the API call and the device cleanup)', () {
    test('deletes the token on the server and forgets it on the phone', () async {
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        'DELETE /notifications/devices/tok-1': (ApiRequest _) =>
            <String, Object?>{'ok': true},
      });

      expect(await removeDeviceToken(api: _api(transport), store: store), isTrue);

      expect(
        transport.requestsTo('DELETE', '/notifications/devices/tok-1'),
        hasLength(1),
      );
      expect(await readStoredDeviceToken(store), isNull);
    });

    test('a token the server no longer has counts as removed', () async {
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        'DELETE /notifications/devices/tok-1': (ApiRequest _) =>
            throw ApiException(statusCode: 404, message: 'gone'),
      });

      expect(await removeDeviceToken(api: _api(transport), store: store), isTrue);
      expect(await readStoredDeviceToken(store), isNull);
    });

    test('offline: reports not removed and keeps the record for a retry', () async {
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{})
        ..failStatus = 0;

      expect(await removeDeviceToken(api: _api(transport), store: store), isFalse);
      expect(await readStoredDeviceToken(store), isNotNull);
    });

    test('a server refusal is not treated as removed', () async {
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        'DELETE /notifications/devices/tok-1': (ApiRequest _) =>
            throw ApiException(statusCode: 500, message: 'boom'),
      });

      expect(await removeDeviceToken(api: _api(transport), store: store), isFalse);
      expect(await readStoredDeviceToken(store), isNotNull);
    });

    test('no token stored: nothing is sent and sign-out may continue', () async {
      final MemoryLocalStore store = await _storeWith(null);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{});

      expect(await removeDeviceToken(api: _api(transport), store: store), isTrue);
      expect(transport.requests, isEmpty);
    });
  });

  group('sign-out', () {
    test('removes the token from the server and the phone, then signs out', () async {
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        'DELETE /notifications/devices/tok-1': (ApiRequest _) =>
            <String, Object?>{'ok': true},
      });
      final ProviderContainer container = _container(transport, store);

      final bool done = await container.read(sessionProvider.notifier).signOut();

      expect(done, isTrue);
      expect(
        transport.requestsTo('DELETE', '/notifications/devices/tok-1'),
        hasLength(1),
      );
      expect(await readStoredDeviceToken(store), isNull);
      expect(container.read(sessionProvider).status, AuthStatus.signedOut);
    });

    test('offline: stays signed in, and the token stays for a retry', () async {
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{})
        ..failStatus = 0;
      final ProviderContainer container = _container(transport, store);

      final bool done = await container.read(sessionProvider.notifier).signOut();

      expect(done, isFalse);
      expect(container.read(sessionProvider).status, AuthStatus.signedIn);
      expect(await readStoredDeviceToken(store), isNotNull);
    });
  });

  group('a different person signing in takes the token over', () {
    test('registers the phone token as the new person; the server moves it', () async {
      // The phone's record still says user-1. user-2 signs in on the same phone.
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        'POST /notifications/devices': (ApiRequest _) =>
            <String, Object?>{'ok': true, 'outcome': 'taken_over'},
      });
      final ProviderContainer container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(() => FixedSession(testSession(id: 'user-2'))),
          localStoreProvider.overrideWithValue(store),
          apiClientProvider.overrideWith((Ref ref) => _api(transport)),
          pushTokenSourceProvider.overrideWithValue(const _FixedToken('tok-1')),
        ],
      );
      addTearDown(container.dispose);

      expect(await container.read(deviceRegistrationProvider.future), isTrue);

      final List<ApiRequest> posts =
          transport.requestsTo('POST', '/notifications/devices');
      expect(posts, hasLength(1));
      expect(posts.single.body, containsPair('token', 'tok-1'));
      // The phone now records user-2 as the owner, so sign-out removes the
      // token on user-2's behalf and not user-1's.
      final StoredDeviceToken? now = await readStoredDeviceToken(store);
      expect(now?.token, 'tok-1');
      expect(now?.userId, 'user-2');
    });

    test('offline at sign-in: the previous record is kept and nothing claims the token', () async {
      // The register call is the only thing that changes ownership. If it fails
      // (offline), the record is left as it was: the phone does not pretend the
      // token is the new person's until the server has accepted it.
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{})
        ..failStatus = 0;
      final ProviderContainer container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(() => FixedSession(testSession(id: 'user-2'))),
          localStoreProvider.overrideWithValue(store),
          apiClientProvider.overrideWith((Ref ref) => _api(transport)),
          pushTokenSourceProvider.overrideWithValue(const _FixedToken('tok-1')),
        ],
      );
      addTearDown(container.dispose);

      await expectLater(
        container.read(deviceRegistrationProvider.future),
        throwsA(isA<ApiException>()),
      );

      expect((await readStoredDeviceToken(store))?.userId, 'user-1');
    });

    test('the same person signing in again just refreshes; the record stays', () async {
      final MemoryLocalStore store = await _storeWith(_stored);
      final FakeTransport transport = FakeTransport(<String, Object? Function(ApiRequest)>{
        'POST /notifications/devices': (ApiRequest _) =>
            <String, Object?>{'ok': true, 'outcome': 'refreshed'},
      });
      final ProviderContainer container = ProviderContainer(
        overrides: [
          sessionProvider.overrideWith(() => FixedSession(testSession(id: 'user-1'))),
          localStoreProvider.overrideWithValue(store),
          apiClientProvider.overrideWith((Ref ref) => _api(transport)),
          pushTokenSourceProvider.overrideWithValue(const _FixedToken('tok-1')),
        ],
      );
      addTearDown(container.dispose);

      expect(await container.read(deviceRegistrationProvider.future), isTrue);
      expect((await readStoredDeviceToken(store))?.userId, 'user-1');
    });
  });
}

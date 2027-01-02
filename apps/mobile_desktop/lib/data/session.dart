import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import 'device_token.dart';
import 'local_store.dart';

/// Where the API lives.
///
/// Overridable at build time (`--dart-define=GOYE_API_URL=…`) so one binary
/// family can point at dev, staging or production. The defaults are the
/// addresses that actually work on each client:
///  - Windows / iOS simulator: `localhost`
///  - Android emulator: `10.0.2.2` (the host loopback)
const String _defaultBaseUrl = String.fromEnvironment(
  'GOYE_API_URL',
  defaultValue: 'http://localhost:3099',
);

/// Android emulator loopback alias. Chosen at runtime by [resolveBaseUrl].
const String androidEmulatorBaseUrl = 'http://10.0.2.2:3099';

/// The base URL for this build, with an emulator-aware override.
///
/// A `--dart-define` always wins, so a real deployment never depends on this
/// heuristic.
String resolveBaseUrl({required bool isAndroid, String? override}) {
  final String? configured = override;
  if (configured != null && configured.isNotEmpty) return configured;
  const String fromEnvironment = _defaultBaseUrl;
  if (fromEnvironment != 'http://localhost:3099') return fromEnvironment;
  return isAndroid ? androidEmulatorBaseUrl : fromEnvironment;
}

/// Persistent store. Overridden in `main()` with the encrypted SQLite store and
/// in widget tests with [MemoryLocalStore].
final Provider<LocalStore> localStoreProvider = Provider<LocalStore>(
  (Ref ref) => MemoryLocalStore(),
);

/// API base URL for this build.
final Provider<String> apiBaseUrlProvider = Provider<String>(
  (Ref ref) => resolveBaseUrl(isAndroid: defaultTargetPlatform == TargetPlatform.android),
);

/// A single API client shared by every screen, so the bearer token and the
/// 401 hook live in one place.
final Provider<ApiClient> apiClientProvider = Provider<ApiClient>((Ref ref) {
  final ApiClient client = ApiClient(
    baseUrl: ref.watch(apiBaseUrlProvider),
    tokenProvider: () async => ref.read(sessionProvider).accessToken,
    onUnauthorized: () => ref.read(sessionProvider.notifier).expireSession(),
  );
  ref.onDispose(client.close);
  return client;
});

/// Where the app is in its sign-in lifecycle.
enum AuthStatus {
  /// Reading the saved session from disk (splash is showing).
  restoring,

  /// No usable session: the login screen is the only route.
  signedOut,

  /// Signed in, but holding an operator-issued password (Phase 6.2).
  ///
  /// A distinct state, not a boolean on `signedIn`: the router must send every
  /// route to the change screen, and the rest of the app must not mount a shell
  /// that would immediately fail its first API call with `password_change_required`.
  mustChangePassword,

  /// Signed in with a token and a resolved caller.
  signedIn,
}

@immutable
class SessionState {
  const SessionState({
    required this.status,
    this.user,
    this.accessToken,
    this.refreshToken,
    this.orgUnitPath,
    this.error,
    this.errorCode,
    this.busy = false,
  });

  const SessionState.restoring() : this(status: AuthStatus.restoring);

  const SessionState.signedOut({String? error, String? errorCode})
    : this(status: AuthStatus.signedOut, error: error, errorCode: errorCode);

  final AuthStatus status;
  final SessionUserModel? user;
  final String? accessToken;
  final String? refreshToken;

  /// ltree path of the caller's unit (null for Admin). Cached so the UI can
  /// explain scope without another round trip.
  final String? orgUnitPath;
  final String? error;

  /// The API's machine-readable reason for [error], kept so the login screen can
  /// say it in the user's language (Phase 4.5). The text in [error] is what the
  /// developer sees; this is what the user sees.
  final String? errorCode;
  final bool busy;

  bool get isSignedIn => status == AuthStatus.signedIn;

  /// True while the account still has the password an operator gave it.
  bool get needsPasswordChange => status == AuthStatus.mustChangePassword;
  bool get isAdmin => user?.role == 'ADMIN';

  /// Levels at which a leader may create units directly beneath their own.
  static const Map<String, String> childLevelOf = <String, String>{
    'country': 'region',
    'region': 'province',
    'province': 'zone',
    'zone': 'area',
    'area': 'parish',
  };

  /// The unit level this role governs, derived from its role name.
  String? get governedLevel {
    final String? role = user?.role;
    if (role == null) return null;
    const Map<String, String> byRole = <String, String>{
      'COUNTRY_LEADER': 'country',
      'REGION_LEADER': 'region',
      'PROVINCE_LEADER': 'province',
      'ZONE_LEADER': 'zone',
      'AREA_LEADER': 'area',
      'PARISH_PASTOR_ADMIN': 'parish',
    };
    return byRole[role];
  }

  /// The level this user may create: one below their own (parish: none).
  String? get creatableChildLevel {
    final String? level = governedLevel;
    if (level == null) return null;
    return childLevelOf[level];
  }

  SessionState copyWith({
    AuthStatus? status,
    SessionUserModel? user,
    String? accessToken,
    String? refreshToken,
    String? orgUnitPath,
    String? error,
    String? errorCode,
    bool? busy,
    bool clearError = false,
  }) => SessionState(
    status: status ?? this.status,
    user: user ?? this.user,
    accessToken: accessToken ?? this.accessToken,
    refreshToken: refreshToken ?? this.refreshToken,
    orgUnitPath: orgUnitPath ?? this.orgUnitPath,
    error: clearError ? null : (error ?? this.error),
    errorCode: clearError ? null : (errorCode ?? this.errorCode),
    busy: busy ?? this.busy,
  );
}

/// Owns authentication: restore on launch, sign in, sign out, refresh expiry.
class AuthController extends Notifier<SessionState> {
  static const String _refreshKey = 'session_refresh_token';

  @override
  SessionState build() => const SessionState.restoring();

  ApiClient get _api => ref.read(apiClientProvider);
  LocalStore get _store => ref.read(localStoreProvider);

  /// Rehydrates a saved refresh token so a returning user skips the login screen.
  Future<void> restore() async {
    final LocalStore store = _store;
    await store.open();
    final Object? saved = await store.read(_refreshKey);
    if (saved is! String || saved.isEmpty) {
      state = const SessionState.signedOut();
      return;
    }
    try {
      // A restored session can still be one that owes a password change: a
      // restricted refresh token is valid for 30 days, and a phone left on the
      // change screen must not come back into the dashboard by restarting.
      //
      // The refresh response carries tokens only, so the flag is discovered from
      // the first authenticated call — `/users/me`, which `_applyTokens` already
      // makes. A 403 `password_change_required` there is not a failure: it is the
      // answer, and `_applyTokens` turns it into the right status.
      await _applyTokens(refreshToken: saved, accessToken: null);
    } catch (_) {
      await store.remove(_refreshKey);
      state = const SessionState.signedOut();
    }
  }

  Future<bool> signInWithPassword(String email, String password) async {
    return _run(() async {
      final ApiResponse<AuthResultModel> res = await _api.authControllerLogin(
        body: PasswordLoginDto(email: email.trim(), password: password),
      );
      await _adopt(res.data);
    });
  }

  /// Sends an OTP. Returns the mock/dev code when the server exposes one (the
  /// provider in dev logs it) so the demo can proceed without an SMS gateway.
  Future<OTPRequestedModel?> requestOtp(String phone) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final ApiResponse<OTPRequestedModel> res = await _api
          .authControllerRequestOtp(body: RequestOtpDto(phone: phone.trim()));
      state = state.copyWith(busy: false);
      return res.data;
    } on ApiException catch (e) {
      state = state.copyWith(busy: false, error: e.message, errorCode: e.code);
      return null;
    }
  }

  Future<bool> verifyOtp(String phone, String code) async {
    return _run(() async {
      final ApiResponse<AuthResultModel> res = await _api
          .authControllerVerifyOtp(
            body: VerifyOtpDto(phone: phone.trim(), code: code.trim()),
          );
      await _adopt(res.data);
    });
  }

  /// Signs the person out. Returns false, and stays signed in, when this phone's
  /// push token could not be removed from the server yet (for example, offline).
  /// The token must be removed while the owner is still signed in: the server
  /// only lets a user delete their own, so completing the sign-out first would
  /// leave this person's notifications going to a phone someone else uses.
  Future<bool> signOut() async {
    final bool tokenGone = await removeDeviceToken(api: _api, store: _store);
    if (!tokenGone) return false;
    final String? token = state.refreshToken;
    if (token != null) {
      // Best effort: a failed logout must not strand the user signed in.
      unawaited(
        _api
            .authControllerLogout(body: RefreshDto(refreshToken: token))
            .catchError((Object _) => ApiResponse<dynamic>(204, null)),
      );
    }
    await _store.remove(_refreshKey);
    _api.bearerToken = null;
    state = const SessionState.signedOut();
    return true;
  }

  /// Called by the API client on a 401: the token is dead, show the login screen.
  void expireSession() {
    if (state.status == AuthStatus.signedOut) return;
    _api.bearerToken = null;
    state = const SessionState.signedOut(
      error: 'Your session expired. Please sign in again.',
    );
  }

  Future<bool> _run(Future<void> Function() action) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      await action();
      state = state.copyWith(busy: false, clearError: true);
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(
        busy: false,
        error: _friendly(e),
        errorCode: _codeFor(e),
      );
      return false;
    } catch (e) {
      state = state.copyWith(busy: false, error: e.toString());
      return false;
    }
  }

  String _friendly(ApiException e) {
    if (e.statusCode == 0) {
      return 'Cannot reach the server. Check your connection and try again.';
    }
    if (e.statusCode == 401) return 'Those details were not accepted.';
    return e.message;
  }

  /// The code for a failure, including the two the client raises itself.
  String? _codeFor(ApiException e) {
    if (e.statusCode == 0) return 'database_unavailable';
    return e.code;
  }

  /// Applies a login result: stores the refresh token, loads the caller.
  Future<void> _adopt(AuthResultModel result) async {
    await _applyTokens(
      accessToken: result.accessToken,
      refreshToken: result.refreshToken,
      user: result.user,
      mustChangePassword: result.mustChangePassword,
    );
  }

  /// Phase 6.2 — replaces an operator-issued password and adopts the full
  /// session the API returns. The password fields are validated by the server;
  /// the screen only checks that the two entries match, because a rule stated in
  /// two places drifts.
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) {
    return _run(() async {
      final ApiResponse<AuthResultModel> res = await _api
          .authControllerChangePassword(
            body: ChangePasswordDto(
              currentPassword: currentPassword,
              newPassword: newPassword,
            ),
          );
      await _adopt(res.data);
    });
  }

  Future<void> _applyTokens({
    required String? accessToken,
    required String? refreshToken,
    SessionUserModel? user,
    bool mustChangePassword = false,
  }) async {
    String? access = accessToken;
    String? refresh = refreshToken;
    SessionUserModel? caller = user;
    if (access == null || access.isEmpty) {
      if (refresh == null) {
        throw ApiException(statusCode: 401, message: 'No token');
      }
      // The generator names this operation after its OpenAPI id, which is
      // capitalised on the refresh route (the only one that re-issues tokens).
      final ApiResponse<TokenPairModel> res = await _api.authControllerRefresh(
        body: RefreshDto(refreshToken: refresh),
      );
      access = res.data.accessToken;
      refresh = res.data.refreshToken;
    }

    _api.bearerToken = access;

    // `/users/me` is the one authenticated call a restricted session cannot make.
    // A 403 with `password_change_required` is therefore how a restored session
    // learns it owes a password change — the refresh response carries tokens only.
    CallerModel? me;
    bool restricted = mustChangePassword;
    try {
      me = (await _api.usersControllerMe()).data;
    } on ApiException catch (e) {
      if (e.code != 'password_change_required') rethrow;
      restricted = true;
    }
    caller ??= SessionUserModel(
      id: me?.id ?? '',
      name: 'Signed in',
      role: me?.role ?? '',
      orgUnitId: me?.orgUnitId,
    );

    // A different person signing in on a shared phone takes this phone's push
    // token over when it registers (deviceRegistrationProvider). Nothing is
    // dropped here, so there is no window where the phone has no token.

    if (refresh != null) await _store.write(_refreshKey, refresh);
    state = SessionState(
      // The restricted session is still a session: the token works, for one
      // endpoint. Status is what stops the app from using it for anything else.
      status: restricted || mustChangePassword
          ? AuthStatus.mustChangePassword
          : AuthStatus.signedIn,
      user: SessionUserModel(
        id: caller.id,
        name: caller.name,
        phone: caller.phone,
        email: caller.email,
        role: caller.role,
        orgUnitId: me?.orgUnitId ?? caller.orgUnitId,
      ),
      accessToken: access,
      refreshToken: refresh,
      orgUnitPath: me?.orgUnitPath,
    );
  }

  /// Releases a startup that is still marked [AuthStatus.restoring] to the
  /// sign-in screen.
  ///
  /// `restore()` itself always resolves (it only reads the local store), so
  /// the one caller that can strand the app on the splash is the release-gate
  /// auto-sign-in in `main.dart`: it runs without awaiting restore, and its
  /// outer timeout can fire while the inner sign-in is still in flight. A
  /// gate build on a machine with no server at its baked-in address then
  /// sat on the splash spinner instead of reaching the login screen. Giving
  /// up explicitly — to the same screen a failed sign-in lands on — is what
  /// keeps that class of hang impossible. A no-op once any real session
  /// state has been reached.
  void failRestore(String error) {
    if (state.status != AuthStatus.restoring) return;
    state = SessionState.signedOut(error: error);
  }
}

  final NotifierProvider<AuthController, SessionState> sessionProvider =
    NotifierProvider<AuthController, SessionState>(AuthController.new);

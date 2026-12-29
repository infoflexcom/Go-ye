import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'common/language.dart';
import 'data/crash_reporting.dart';
import 'data/credentials.dart';
import 'data/file_local_store.dart';
import 'data/local_store.dart';
import 'data/session.dart';
import 'data/sync_providers.dart';
import 'data/updater.dart';
import 'features/help/tour_seen.dart';

/// Entry point for Android, iOS and Windows — one `main`, one app.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Before any screen formats a date: `DateFormat` throws for a locale whose
  // data was never loaded, and a list row is the first place it happens.
  initialiseDateFormatting();

  // The offline store lives under the app's own support directory. Resolved
  // without path_provider so the same code path also works in a plain test.
  final Directory support = _supportDirectory();
  // A store that cannot open must not take the app down with it: the first
  // Android run proved the point (the app's working directory is `/`, so the
  // old path built `/goye_data` and `open()` threw before the first frame).
  // Falling back to the in-memory store keeps the app usable, and the queue
  // simply does not survive a restart on a device with no writable storage.
  LocalStore store = FileLocalStore(support);
  try {
    await store.open();
  } catch (e) {
    debugPrint('GoYe: local store unavailable at ${support.path}: $e');
    store = MemoryLocalStore();
    await store.open();
  }

  // Phase 5.3: catch crashes before the first frame.
  //
  // Installed here, not after the store opens, because the store itself is a
  // place the app has failed before (the Android cwd is `/`). The DSN arrives at
  // build time; with none set, reporting is off and crashes are printed, which is
  // what a developer running locally wants.
  // One source for "what version is this": the updater's AppVersion reads the
  // same two build-time constants, so a crash report and an update check can
  // never disagree about the build the user is running.
  final AppVersion appVersion = AppVersion.compileTime();
  final ProviderContainer container = ProviderContainer(
    overrides: [
      localStoreProvider.overrideWithValue(store),
    ],
  );

  // The language the app speaks: the user's saved choice, or the device's own
  // language on first run. Loaded before the first frame so the shell does not
  // paint English and then switch.
  try {
    await container.read(languageProvider.notifier).load(
      deviceLocale: PlatformDispatcher.instance.locale,
    );
  } catch (e) {
    // A store that will not open must not cost the user their language choice
    // for the session; English is a working fallback.
    debugPrint('GoYe: language preference unavailable: $e');
  }

  // Phase 7.1: which tours this device has already shown. Loaded before the
  // router is built, because the router reads it in `redirect` — a late load
  // would show the dashboard for one frame and then jump to the tour.
  try {
    await container.read(tourSeenProvider.notifier).load();
  } catch (e) {
    // Same reasoning as the language preference: a store that will not open
    // must not stop the app, and showing the tour again is a small cost.
    debugPrint('GoYe: tour state unavailable: $e');
  }

  // A build-time sign-in for the release-gate automation. Empty unless the
  // binary was built with --dart-define=GOYE_GATE_EMAIL=…, so a shipped app
  // never carries a password and the gate never has to click blind
  // coordinates.
  final GateCredentials gate = GateCredentials.fromEnvironment();
  if (gate.isComplete) {
    // Deliberately NOT awaited before the first frame: with no network the
    // request would sit on its socket and the app would show nothing at all
    // (the blank screen the emulator gate photographed). The frame paints, the
    // router shows the login screen, and the dashboard appears when the session
    // lands.
    unawaited(_gateSignIn(container, gate));
  } else {
    // Restore the saved session before the first frame, so a returning user
    // never sees the login screen flash.
    await container.read(sessionProvider.notifier).restore();
  }
  try {
    await container.read(syncRunnerProvider.notifier).flush();
  } catch (_) {
    // Offline at launch is normal in the field: the queue keeps the writes and
    // the badge tells the user how many are waiting.
  }
  // Reading the provider is what starts it listening to the queue; the badge
  // then tracks every enqueue and flush without extra wiring.
  container.read(pendingSyncCountProvider);

  // The install id needs a store, so the reporter is built after the store is
  // open — still before runApp, and therefore before any screen can fail.
  final CrashReporter crashReporter = CrashReporter(
    store: store,
    endpoint: CrashEndpoint.parse(
      const String.fromEnvironment('GOYE_SENTRY_DSN'),
    ),
    appVersion: appVersion.version,
    installId: await installIdFor(store),
  );
  installCrashHandlers(crashReporter);
  // Anything queued on a previous run goes now, while there is a network.
  unawaited(crashReporter.flush());

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const GoYeApp(),
    ),
  );
}

/// Per-platform writable location for the local database.
///
/// Windows: %LOCALAPPDATA%\GoYe — deliberately *Local*, not Roaming. This folder
/// holds the replay queue for writes that have not reached the server yet, and
/// those writes were made at a particular device by a particular person off an
/// intermittent connection. Roaming would copy the queue to every machine the
/// account signs in on (an office desktop and a home laptop), where two copies of
/// the same unsent write would then race each other onto the server. Device state
/// belongs on the device; the server is the only thing that should roam.
///
/// Android/iOS: the app's private directory, derived from TMPDIR (the framework
/// has no path_provider here). Using env vars keeps this dependency-free; D-18
/// moves it into SQLCipher + a proper platform directory API.
Directory _supportDirectory() {
  final Map<String, String> env = Platform.environment;
  // An explicit override wins: useful for the desktop gate and for a shared
  // profile on a Windows workstation.
  final String? override = env['GOYE_DATA_DIR'];
  if (override != null && override.isNotEmpty) return Directory(override);
  if (Platform.isAndroid || Platform.isIOS) {
    // The app's own data directory. Android gives an app process a TMPDIR of
    // `<data>/cache`, so its parent is the writable private directory; iOS
    // points TMPDIR at `<container>/tmp`. Neither `HOME` nor the working
    // directory is the app sandbox (the cwd is `/`, which is read-only).
    final String? tmp = env['TMPDIR'];
    if (tmp != null && tmp.isNotEmpty) {
      final Directory parent = Directory(tmp).parent;
      if (parent.path.isNotEmpty && parent.path != '/') return parent;
    }
    return Directory.systemTemp;
  }
  if (Platform.isWindows) {
    // APPDATA is the Roaming profile; LOCALAPPDATA is the device one. See above.
    final String base = env['LOCALAPPDATA'] ?? env['USERPROFILE'] ?? '.';
    return Directory('$base\\GoYe');
  }
  if (Platform.isMacOS) {
    final String home = env['HOME'] ?? '.';
    return Directory('$home/Library/Application Support/GoYe');
  }
  if (Platform.isLinux) {
    final String home = env['HOME'] ?? '.';
    return Directory('$home/.local/share/goye');
  }
  return Directory('${env['HOME'] ?? '.'}/goye_data');
}

/// Signs a release-gate build in, and reports the outcome on the device log.
///
/// Everything is caught on purpose: this runs before `runApp`, so an exception
/// here would leave the app with no frame at all — a blank screen that says
/// nothing, which is exactly what the first emulator run produced. The token,
/// the resolved unit and the failure reason are printed instead, and the login
/// screen remains a usable fallback.
Future<void> _gateSignIn(
  ProviderContainer container,
  GateCredentials gate,
) async {
  bool ok = false;
  String failure = 'none';
  try {
    ok = await container
        .read(sessionProvider.notifier)
        .signInWithPassword(gate.email!, gate.password!)
        .timeout(
          const Duration(seconds: 90),
          onTimeout: () => throw TimeoutException('sign-in timed out'),
        );
  } catch (e) {
    // A missing plugin, a refused socket: report it instead of dying silently.
    failure = e.toString();
  }
  SessionState signed;
  try {
    signed = container.read(sessionProvider);
  } catch (e) {
    signed = SessionState.signedOut(error: e.toString());
  }
  if (failure == 'none' && signed.error != null) failure = signed.error!;
  if (signed.status == AuthStatus.restoring) {
    // The outer timeout above fired while the inner sign-in is still in
    // flight (or never lands): the session has not left `restoring`, which
    // is the state that pins the router to the splash screen. Release it to
    // the sign-in screen explicitly — a gate build on a machine with no
    // server at its baked-in address must degrade to the login form, not
    // sit on the spinner. See AuthController.failRestore.
    container.read(sessionProvider.notifier).failRestore(
          'Cannot reach the server. Check your connection and try again.',
        );
    signed = container.read(sessionProvider);
    if (failure == 'none') failure = signed.error ?? 'sign-in did not complete';
  }
  final String line =
      'GOYE_GATE login ok=$ok status=${signed.status.name} '
      'unit=${signed.user?.orgUnitId ?? 'none'} error=$failure';
  debugPrint(line);

  // The same result on disk, because a Windows GUI binary has no stdout the
  // gate can read. Written next to the local database, which the gate knows the
  // location of on every platform.
  try {
    final File status = File('${_supportDirectory().path}/gate-status.txt');
    await status.parent.create(recursive: true);
    await status.writeAsString(line, flush: true);
  } catch (_) {
    // Read-only storage: the log line above is still the record.
  }
}

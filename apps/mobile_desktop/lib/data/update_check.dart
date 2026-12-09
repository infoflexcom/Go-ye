/// Phase 6.5 — when a client learns it is out of date, and what it does then.
///
/// The API publishes one release per platform ([UpdateCheckModel]); this file
/// turns that into a banner inside the shell. Two behaviours, deliberately
/// different per platform:
///
///  - **Windows** updates itself: download, verify the published SHA-256, run the
///    signed installer, quit. The whole point of a self-updater is that a parish
///    office with no IT department can stay current.
///  - **Android and iOS** cannot self-update off-store, so the banner only *tells*
///    the user and points at the store. Offering a button that cannot work would
///    be worse than a sentence.
///
/// A *required* update is not dismissible. The API refuses requests from a build
/// below `minimumVersion` (`client_too_old`), so a dismissible banner would leave
/// the user in an app where every screen shows an error they cannot fix.
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:goye_api/goye_api.dart';

import '../common/language.dart';
import '../theme/app_theme.dart';
import 'session.dart';
import 'updater.dart';

/// `android`, `ios` or `windows` — the three the API publishes.
String currentPlatform() {
  if (kIsWeb) return 'windows';
  if (Platform.isAndroid) return 'android';
  if (Platform.isIOS) return 'ios';
  return 'windows';
}

/// The installer for this build: real on Windows, absent elsewhere.
///
/// A const-constructed singleton rather than a nullable field, so `_update` has
/// nothing to null-check and cannot run an installer on a phone by mistake.
UpdateInstaller installerForPlatform() => const WindowsInstaller();

/// The published release for this platform, or null.
///
/// Never throws: an update check that fails must not stop the app from opening.
/// A parish with a flaky connection still needs to record a convert, and a
/// thrown exception here would be caught by nobody and reported as a crash on a
/// version that is perfectly fine.
final FutureProvider<UpdateCheckModel?> updateCheckProvider =
    FutureProvider<UpdateCheckModel?>((Ref ref) async {
      final ApiClient api = ref.watch(apiClientProvider);
      final AppVersion here = AppVersion.compileTime();
      try {
        final ApiResponse<UpdateCheckModel> res = await api.call<UpdateCheckModel>(
          (String baseUrl, Map<String, String> headers) => ApiRequest(
            method: 'GET',
            url: '/releases/latest',
            baseUrl: baseUrl,
            headers: headers,
            query: <String, String>{
              'platform': currentPlatform(),
              'version': here.version,
              'build': '${here.build}',
            },
            expectStatus: 200,
          ),
          decode: (Object? json) =>
              UpdateCheckModel.fromJson(json as Map<String, dynamic>),
        );
        return res.data;
      } on ApiException catch (e) {
        // 404 is "this deployment publishes no releases", which during a pilot
        // is normal, not an error worth surfacing.
        debugPrint('GoYe: update check unavailable (${e.statusCode}).');
        return null;
      } on Exception catch (e) {
        debugPrint('GoYe: update check failed: $e');
        return null;
      }
    });

/// Two tints derived from the brand red and navy, rather than new palette
/// entries: the banner is a strip, not a brand surface, and inventing a fifth
/// colour here is how a palette stops meaning anything.
const Color _requiredTint = Color(0xFFFDECEA);
const Color _optionalTint = Color(0xFFE8EEF9);

/// What the user sees, once they are inside the product.
class UpdateBanner extends ConsumerStatefulWidget {
  const UpdateBanner({super.key});

  static const Key bannerKey = Key('update-banner');
  static const Key actionKey = Key('update-action');
  static const Key laterKey = Key('update-later');

  @override
  ConsumerState<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends ConsumerState<UpdateBanner> {
  bool _dismissed = false;
  bool _busy = false;
  String? _message;

  Future<void> _update(UpdateCheckModel release) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final Strings strings = ref.read(stringsProvider);
    final HttpClient client = HttpClient();
    try {
      final File installer = await downloadVerified(
        release,
        client: client,
        installer: installerForPlatform(),
      );
      // Kept on screen for the moment before the app closes: an installer that
      // takes four seconds to appear looks like a button that did nothing.
      setState(() => _message = strings.get('updateRestartToFinish'));
      await Future<void>.delayed(const Duration(milliseconds: 400));
      await installerForPlatform().launch(installer);
      // The installer takes over; the app is asked to close so the files are not
      // locked while Inno Setup replaces them.
      exit(0);
    } on UpdateRefused catch (e) {
      // The reason is already a sentence for the user ("the download does not
      // match the published checksum"), so it is shown as-is rather than
      // flattened into a generic failure.
      setState(() {
        _busy = false;
        _message = e.reason;
      });
    } on Exception catch (e) {
      setState(() {
        _busy = false;
        _message = strings.get('updateFailed');
      });
      debugPrint('GoYe: update failed: $e');
    } finally {
      client.close(force: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AsyncValue<UpdateCheckModel?> check = ref.watch(updateCheckProvider);
    if (_dismissed) return const SizedBox.shrink();

    // Nothing at all while loading or when there is no release: the check is
    // background information, and a spinner in the product's top edge would make
    // every launch look busy for no reason.
    final UpdateCheckModel? release = check.when(
      data: (UpdateCheckModel? value) => value,
      loading: () => null,
      error: (Object _, StackTrace? __) => null,
    );
    if (release == null) return const SizedBox.shrink();

    final UpdateAction action = decideUpdateFor(
      release,
      AppVersion.compileTime(),
    );
    if (action == UpdateAction.none) return const SizedBox.shrink();

    final Strings strings = ref.read(stringsProvider);
    final bool required = action == UpdateAction.required;
    final bool canInstall = currentPlatform() == 'windows';

    return Material(
      key: UpdateBanner.bannerKey,
      color: required ? _requiredTint : _optionalTint,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: <Widget>[
              Icon(
                required ? Icons.error_outline : Icons.system_update_alt,
                size: 20,
                color: required ? GoYeColors.red : GoYeColors.navyLight,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      strings.get(required ? 'updateRequired' : 'updateAvailable'),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (_message != null)
                      Text(_message!, style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              if (_busy)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else if (canInstall)
                TextButton(
                  key: UpdateBanner.actionKey,
                  onPressed: () => _update(release),
                  child: Text(strings.get('updateNow')),
                )
              else
                // No button on a phone: the store does the installing, and a
                // button that opened nothing would be a lie. The text names the
                // version, which is what a user quotes to their leader.
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    release.latestVersion,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
              if (!required && !_busy)
                IconButton(
                  key: UpdateBanner.laterKey,
                  tooltip: strings.get('later'),
                  onPressed: () => setState(() => _dismissed = true),
                  icon: const Icon(Icons.close, size: 18),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

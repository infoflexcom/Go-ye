import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where the helpdesk is reachable, supplied at build time.
///
/// Compile-time (`String.fromEnvironment`, the same mechanism as
/// `GateCredentials`) because it differs per build — an RCCM national build and
/// a diocese's own build point at different numbers — and because the screen
/// that tells someone what to do when the network is down cannot itself need
/// the network. A number compiled into a published APK is public anyway; there
/// is no secret here, which is why this is a `--dart-define` and not a setting.
///
/// Build with:
///     flutter build apk --dart-define=GOYE_HELPDESK_WHATSAPP=2348012345678 \
///                       --dart-define=GOYE_HELPDESK_PHONE=+2348012345678
@immutable
class HelpdeskContact {
  const HelpdeskContact({this.whatsApp = '', this.phone = ''});

  /// Digits only, or with a leading `+`. Normalised before use.
  final String whatsApp;

  /// A human-readable phone number for the dialler.
  final String phone;

  static const String _waFromEnv =
      String.fromEnvironment('GOYE_HELPDESK_WHATSAPP');
  static const String _phoneFromEnv =
      String.fromEnvironment('GOYE_HELPDESK_PHONE');

  factory HelpdeskContact.fromEnvironment() => const HelpdeskContact(
        whatsApp: _waFromEnv,
        phone: _phoneFromEnv,
      );

  /// `wa.me` link, or null when no number was compiled in.
  ///
  /// `wa.me` is the documented deep link that works on Android, iOS and in a
  /// desktop browser without knowing which of the three is reading it — which
  /// is why this app can have a support button on all three clients without a
  /// window-manager plugin per platform.
  Uri? get whatsAppUri {
    final String digits = _digitsOnly(whatsApp);
    if (digits.isEmpty) return null;
    return Uri.https('wa.me', '/$digits', <String, String>{
      'text': 'Go-Ye support',
    });
  }

  /// `tel:` link, or null when no number was compiled in.
  Uri? get dialUri {
    final String trimmed = phone.trim();
    if (trimmed.isEmpty) return null;
    return Uri(scheme: 'tel', path: trimmed);
  }

  /// True when a support button will do something.
  bool get isConfigured => whatsAppUri != null || dialUri != null;

  /// What a user can type if the button cannot open anything.
  String get displayText {
    final String wa = whatsApp.trim();
    if (wa.isNotEmpty) return 'wa.me/${_digitsOnly(wa)}';
    return phone.trim();
  }

  static String _digitsOnly(String raw) => raw.replaceAll(RegExp(r'[^0-9]'), '');

  /// Opens a URL with whatever the platform provides.
  ///
  /// No `url_launcher` plugin: this app keeps its native dependency list to what
  /// the three clients need to work offline, and a support link is not worth a
  /// plugin that must build on Android, iOS and Windows. Instead it shells out to
  /// the OS handler the platform already has (D-55), which has the advantage of
  /// being one code path for all three — and the disadvantage that a hardened
  /// desktop may have no handler, so every caller must be able to fall back to
  /// showing [displayText].
  static Future<bool> Function(Uri uri) launcher = _launchWithOs;

  Future<bool> openWhatsApp() async {
    final Uri? uri = whatsAppUri;
    return uri != null && await launcher(uri);
  }

  Future<bool> openDialler() async {
    final Uri? uri = dialUri;
    return uri != null && await launcher(uri);
  }

  static Future<bool> _launchWithOs(Uri uri) async {
    try {
      final ProcessResult result;
      if (Platform.isWindows) {
        // `start` is a cmd builtin; the empty title argument is required or a
        // quoted URL is treated as a window title.
        result = await Process.run('cmd', <String>['/c', 'start', '', '$uri']);
      } else if (Platform.isMacOS) {
        result = await Process.run('open', <String>['$uri']);
      } else if (Platform.isAndroid) {
        // `am start` exists on every Android build; no plugin, no permission.
        result = await Process.run('am', <String>[
          'start',
          '-a',
          'android.intent.action.VIEW',
          '-d',
          '$uri',
        ]);
      } else if (Platform.isIOS) {
        // iOS gives an app no way to open a URL without a plugin, so the button
        // degrades to showing the number. Stated rather than faked.
        return false;
      } else {
        result = await Process.run('xdg-open', <String>['$uri']);
      }
      return result.exitCode == 0;
    } catch (_) {
      // No handler, no permission, no shell: the caller shows the text instead.
      return false;
    }
  }
}

final Provider<HelpdeskContact> helpdeskProvider =
    Provider<HelpdeskContact>((Ref ref) => HelpdeskContact.fromEnvironment());

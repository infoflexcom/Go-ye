import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_strings.dart';
import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../common/sign_out.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';

/// Phase 6.2 — the screen an account sees once, on its first sign-in.
///
/// The account was created by an operator with a generated password. Until that
/// password is replaced, the API refuses every call but this one, so this screen
/// is not a nag: it is the only thing the session can do. The client still shows
/// it deliberately — a request that fails with 403 everywhere else is a worse
/// first impression than a form that says why.
///
/// It cannot be dismissed. There is no back button and no skip: the server would
/// refuse whatever is behind it.
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  static const Key currentFieldKey = Key('change-current');
  static const Key newFieldKey = Key('change-new');
  static const Key confirmFieldKey = Key('change-confirm');
  static const Key submitKey = Key('change-submit');
  static const Key errorKey = Key('change-error');
  static const Key signOutKey = Key('change-signout');

  @override
  ConsumerState<ChangePasswordScreen> createState() =>
      _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final TextEditingController _current = TextEditingController();
  final TextEditingController _next = TextEditingController();
  final TextEditingController _confirm = TextEditingController();
  bool _reveal = false;
  String? _localError;

  /// Mirrors the server's rule. The server is still the authority — this exists
  /// so the user is told before they press the button, not after a round trip.
  static const int minLength = 12;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final Strings strings = ref.read(stringsProvider);
    setState(() => _localError = null);

    if (_current.text.isEmpty) {
      setState(() => _localError = strings.get('enterCurrentPassword'));
      return;
    }
    if (_next.text.length < minLength) {
      setState(() => _localError = strings.get('passwordTooShort'));
      return;
    }
    if (_next.text != _confirm.text) {
      setState(() => _localError = strings.get('passwordsDoNotMatch'));
      return;
    }
    if (_next.text == _current.text) {
      setState(() => _localError = strings.get('passwordUnchanged'));
      return;
    }

    await ref
        .read(sessionProvider.notifier)
        .changePassword(
          currentPassword: _current.text,
          newPassword: _next.text,
        );
    // On success the session provider flips to `signedIn` and the router's
    // redirect takes over — no navigation from here, so there is one place that
    // decides where a signed-in user goes.
  }

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final Strings strings = ref.watch(stringsProvider);
    final String? error = _localError ?? session.error;
    final bool busy = session.busy;

    return Scaffold(
      backgroundColor: GoYeColors.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      width: 72,
                      height: 72,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    strings.get('chooseYourPassword'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.get('chooseYourPasswordWhy'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    key: ChangePasswordScreen.currentFieldKey,
                    controller: _current,
                    obscureText: !_reveal,
                    autofillHints: const <String>[AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: strings.get('currentPassword'),
                      prefixIcon: const Icon(Icons.lock_outline),
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: ChangePasswordScreen.newFieldKey,
                    controller: _next,
                    obscureText: !_reveal,
                    autofillHints: const <String>[AutofillHints.newPassword],
                    decoration: InputDecoration(
                      labelText: strings.get('newPassword'),
                      helperText: strings.get('passwordHelper'),
                      prefixIcon: const Icon(Icons.key_outlined),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _reveal
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        tooltip: strings.get('showPassword'),
                        onPressed: () => setState(() => _reveal = !_reveal),
                      ),
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: ChangePasswordScreen.confirmFieldKey,
                    controller: _confirm,
                    obscureText: !_reveal,
                    decoration: InputDecoration(
                      labelText: strings.get('confirmPassword'),
                      prefixIcon: const Icon(Icons.key_outlined),
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                  if (error != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Container(
                      key: ChangePasswordScreen.errorKey,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: GoYeColors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.error_outline,
                            color: GoYeColors.red,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _localError != null
                                  ? error
                                  : translateError(
                                      session.errorCode,
                                      error,
                                      strings,
                                    ),
                              style: const TextStyle(color: GoYeColors.red),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      key: ChangePasswordScreen.submitKey,
                      onPressed: busy ? null : _submit,
                      child: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(strings.get('savePassword')),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // The one escape: if this is the wrong account, the person must
                  // be able to leave. Signing out is allowed by the API for a
                  // restricted session, and it is the only other thing that is.
                  TextButton(
                    key: ChangePasswordScreen.signOutKey,
                    onPressed: busy
                        ? null
                        : () => signOutAndReport(context, ref),
                    child: Text(strings.get('signOut')),
                  ),
                  const SizedBox(height: 18),
                  Center(
                    child: Text(
                      GoYeStrings.builtBy,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_strings.dart';
import '../../common/error_text.dart';
import '../../common/language.dart';
import '../../data/session.dart';
import '../../theme/app_theme.dart';

/// Sign-in for every client.
///
/// Two doors, matching the backend: email + password for Admin, phone OTP for
/// every field user (a leader may not choose a password: docs/ASSUMPTIONS.md
/// A-14). The chosen door is remembered for the session so a clerk returning to
/// the device lands where they left off.
enum LoginMode { phone, email }

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  static const Key emailFieldKey = Key('login-email');
  static const Key passwordFieldKey = Key('login-password');
  static const Key phoneFieldKey = Key('login-phone');
  static const Key otpFieldKey = Key('login-otp');
  static const Key submitKey = Key('login-submit');
  static const Key requestOtpKey = Key('login-request-otp');
  static const Key errorKey = Key('login-error');
  static const Key languageKey = Key('login-language');

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final TextEditingController _email = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _phone = TextEditingController();
  final TextEditingController _otp = TextEditingController();
  LoginMode _mode = LoginMode.phone;
  bool _codeSent = false;
  String? _localError;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _phone.dispose();
    _otp.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!mounted) return;
    final AuthController auth = ref.read(sessionProvider.notifier);
    final Strings strings = ref.read(stringsProvider);
    setState(() => _localError = null);
    if (_mode == LoginMode.email) {
      if (_email.text.trim().isEmpty || _password.text.isEmpty) {
        setState(() => _localError = strings.get('enterEmailPassword'));
        return;
      }
      await auth.signInWithPassword(_email.text, _password.text);
      return;
    }
    if (!_codeSent) {
      final bool ok = await _requestCode();
      if (ok && mounted) setState(() => _codeSent = true);
      return;
    }
    if (!mounted) return;
    if (_otp.text.trim().length != 6) {
      setState(() => _localError = strings.get('codeIsSixDigits'));
      return;
    }
    await auth.verifyOtp(_phone.text, _otp.text);
  }

  Future<bool> _requestCode() async {
    final Strings strings = ref.read(stringsProvider);
    if (_phone.text.trim().isEmpty) {
      setState(() => _localError = strings.get('enterPhone'));
      return false;
    }
    final result = await ref
        .read(sessionProvider.notifier)
        .requestOtp(_phone.text);
    return result != null;
  }

  @override
  Widget build(BuildContext context) {
    final SessionState session = ref.watch(sessionProvider);
    final Strings strings = ref.watch(stringsProvider);
    final String? error = _localError ?? session.error;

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
                      width: 96,
                      height: 96,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    GoYeStrings.appName,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    GoYeStrings.tagline,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 28),
                  SegmentedButton<LoginMode>(
                    segments: <ButtonSegment<LoginMode>>[
                      ButtonSegment<LoginMode>(
                        value: LoginMode.phone,
                        icon: const Icon(Icons.sms_outlined),
                        label: Text(strings.get('phoneLogin')),
                      ),
                      ButtonSegment<LoginMode>(
                        value: LoginMode.email,
                        icon: const Icon(Icons.admin_panel_settings_outlined),
                        label: Text(strings.get('adminLogin')),
                      ),
                    ],
                    selected: <LoginMode>{_mode},
                    onSelectionChanged: (Set<LoginMode> next) {
                      setState(() {
                        _mode = next.first;
                        _codeSent = false;
                        _localError = null;
                      });
                    },
                  ),
                  const SizedBox(height: 20),
                  if (_mode == LoginMode.email)
                    ..._emailFields(strings)
                  else
                    ..._phoneFields(strings),
                  if (error != null) ...<Widget>[
                    const SizedBox(height: 14),
                    Container(
                      key: LoginScreen.errorKey,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: GoYeColors.red.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(Icons.error_outline, color: GoYeColors.red, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              // The session stores the API's code alongside its
                              // English text; the user gets a sentence in the
                              // language they chose (Phase 4.5).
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
                  FilledButton(
                    key: LoginScreen.submitKey,
                    onPressed: session.busy ? null : _submit,
                    child: session.busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          )
                        : Text(
                            _mode == LoginMode.email
                                ? strings.get('signIn')
                                : (_codeSent ? strings.get('verify') : strings.get('sendCode')),
                          ),
                  ),
                  const SizedBox(height: 16),
                  _LanguageRow(key: LoginScreen.languageKey),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _emailFields(Strings strings) => <Widget>[
        TextField(
          key: LoginScreen.emailFieldKey,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const <String>[AutofillHints.username],
          decoration: InputDecoration(
            labelText: strings.get('email'),
            prefixIcon: const Icon(Icons.mail_outline),
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: LoginScreen.passwordFieldKey,
          controller: _password,
          obscureText: true,
          autofillHints: const <String>[AutofillHints.password],
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: strings.get('password'),
            prefixIcon: const Icon(Icons.lock_outline),
            border: const OutlineInputBorder(),
          ),
        ),
      ];

  List<Widget> _phoneFields(Strings strings) => <Widget>[
        TextField(
          key: LoginScreen.phoneFieldKey,
          controller: _phone,
          enabled: !_codeSent,
          keyboardType: TextInputType.phone,
          inputFormatters: <TextInputFormatter>[
            FilteringTextInputFormatter.allow(RegExp(r'[0-9+\s-]')),
          ],
          decoration: InputDecoration(
            labelText: strings.get('phone'),
            hintText: '+2348012345678',
            prefixIcon: const Icon(Icons.phone_outlined),
            border: const OutlineInputBorder(),
          ),
        ),
        if (_codeSent) ...<Widget>[
          const SizedBox(height: 12),
          TextField(
            key: LoginScreen.otpFieldKey,
            controller: _otp,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: strings.get('code'),
              counterText: '',
              prefixIcon: const Icon(Icons.password_outlined),
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ];
}

class _LanguageRow extends ConsumerWidget {
  const _LanguageRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final GoYeLanguage current = ref.watch(languageProvider);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        const Icon(Icons.language, size: 18, color: GoYeColors.textMuted),
        const SizedBox(width: 8),
        DropdownButton<GoYeLanguage>(
          value: current,
          underline: const SizedBox.shrink(),
          items: GoYeLanguage.values
              .map(
                (GoYeLanguage language) => DropdownMenuItem<GoYeLanguage>(
                  value: language,
                  child: Text(language.label),
                ),
              )
              .toList(),
          onChanged: (GoYeLanguage? language) {
            if (language != null) {
              ref.read(languageProvider.notifier).select(language);
            }
          },
        ),
      ],
    );
  }
}

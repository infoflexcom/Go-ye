/// The release-gate account, supplied at build time.
///
/// The Android and Windows smoke tests have to prove that the *real* sign-in
/// form reaches the dashboard. Clicking at fixed screen coordinates does not
/// prove that: a different window size or a slower first frame turns the gate
/// into a test of the runner's pixel layout. Instead the gate build carries the
/// account and the app signs in once at start-up, exactly like a stored session.
///
/// Compile-time only (`String.fromEnvironment`), so the values are constant-
/// folded into the gate binaries and a normal build has no credentials at all.
class GateCredentials {
  const GateCredentials({this.email, this.password});

  final String? email;
  final String? password;

  static const String _email = String.fromEnvironment('GOYE_GATE_EMAIL');
  static const String _password = String.fromEnvironment('GOYE_GATE_PASSWORD');

  factory GateCredentials.fromEnvironment() => const GateCredentials(
        email: _email == '' ? null : _email,
        password: _password == '' ? null : _password,
      );

  /// True only when this is a gate build.
  bool get isComplete =>
      (email != null && email!.isNotEmpty) &&
      (password != null && password!.isNotEmpty);

  @override
  String toString() => 'GateCredentials(email: ${email ?? 'none'}, '
      'password: ${isComplete ? 'set' : 'unset'})';
}

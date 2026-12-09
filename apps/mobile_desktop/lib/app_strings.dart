/// Brand strings for the app shell. Kept in one place so the
/// "Built by Infoflex" credit cannot drift across platforms.
abstract final class GoYeStrings {
  static const String appName = 'Go-Ye';
  static const String tagline = 'Soul-Winning & Follow-Up Portal';
  static const String organisation = 'RCCG Evangelism Directorate';
  static const String builtBy = 'Built by Infoflex';
  /// The display version. Unused by the product today — the version a build
  /// actually *reports* comes from `AppVersion.compileTime()` in
  /// `data/updater.dart`, because an update check must agree with the artefact
  /// the store published — but kept in step so a future "About" screen cannot
  /// quote a version two releases old.
  static const String version = '0.8.0';
}

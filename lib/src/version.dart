// Auto-updated on each commit — check this matches the running app.
const int kBuildNumber = 169;

// FP-207: version 0.1 (David, 2026-12-09: "Can we start at 0.1"). pubspec.yaml
// `version:` agrees: <major>.<minor>.<build>-<qualifier>+<build>; bump both
// (test/fp207_app_name_test.dart checks it).
const int kVersionMajor = 0;
const int kVersionMinor = 1;

/// 'alpha', 'beta', 'rc.1', or '' for production.
const String kVersionQualifier = 'alpha';

/// Full semver-style string: 0.1.164-alpha
String get kVersionString {
  final q = kVersionQualifier.isEmpty ? '' : '-$kVersionQualifier';
  return '$kVersionMajor.$kVersionMinor.$kBuildNumber$q';
}

/// Shorter form: v0.1.164-alpha
String get kVersionBadge => 'v$kVersionString';

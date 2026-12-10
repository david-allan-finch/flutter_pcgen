// Copyright 2026 (C) William de'Lara
//
// This library is free software; you can redistribute it and/or modify it under
// the terms of the GNU Lesser General Public License as published by the Free
// Software Foundation; either version 2.1 of the License, or (at your option)
// any later version.
//
// This library is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for more
// details.
//
// You should have received a copy of the GNU Lesser General Public License
// along with this library; if not, write to the Free Software Foundation, Inc.,
// 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA

// Auto-updated on each commit — check this matches the running app.
const int kBuildNumber = 178;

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

// Copyright 2013 (C) James Dempsey <jdempsey@users.sourceforge.net>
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
//
// Translation of pcgen.io.migration.MigrationUtils

/// Utility methods for migrating PCG character files between versions.
class MigrationUtils {
  MigrationUtils._();

  /// Returns the migration version for the given string.
  static List<int> parseVersion(String versionStr) {
    final parts = versionStr.split('.');
    return parts.map((p) => int.tryParse(p) ?? 0).toList();
  }

  /// Java's CoreUtility.convertVersionToNumber: the first three numbers of
  /// [version] (split on space, '.' or '-'); a part that is not a number, or
  /// missing, is 0.
  static List<int> convertVersionToNumber(String? version) {
    final out = [0, 0, 0];
    if (version == null) return out;
    final tokens = version.trim().split(RegExp(r'[ .\-]'));
    for (var i = 0; i < 3 && i < tokens.length; i++) {
      out[i] = int.tryParse(tokens[i]) ?? 0;
    }
    return out;
  }

  /// Java's CoreUtility.compareVersions on major, minor, patch.
  static int compareVersions(List<int> ver, List<int> compVer) {
    for (var i = 0; i < 3; i++) {
      final a = i < ver.length ? ver[i] : 0;
      final b = i < compVer.length ? compVer[i] : 0;
      if (a != b) return a.compareTo(b);
    }
    return 0;
  }

  /// Java's CoreUtility.sameMajorMinorVer.
  static bool sameMajorMinorVer(List<int> a, List<int> b) =>
      compareVersions([a[0], a[1], 0], [b[0], b[1], 0]) == 0;

  static bool isVersionLessThan(List<int> version, List<int> compareTo) {
    for (int i = 0; i < compareTo.length; i++) {
      final v = i < version.length ? version[i] : 0;
      if (v < compareTo[i]) return true;
      if (v > compareTo[i]) return false;
    }
    return false;
  }
}

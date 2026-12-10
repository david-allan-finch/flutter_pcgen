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
// Translation of pcgen.core.system.MigrationRule

import 'package:flutter_pcgen/src/io/migration/migration_utils.dart';

/// Describes how to migrate an object key from one version to another.
class MigrationRule {
  final ObjectType objectType;
  String? oldKey;
  String? newKey;
  String? oldCategory;
  String? newCategory;
  String? maxVer;
  String? maxDevVer;
  String? minVer;
  String? minDevVer;

  /// Creates a migration rule for a categorized object (e.g. ABILITY).
  MigrationRule.categorized(this.objectType, this.oldCategory, this.oldKey)
      : assert(objectType.isCategorized);

  /// Creates a migration rule for a non-categorized object (e.g. RACE).
  MigrationRule.uncategorized(this.objectType, this.oldKey)
      : assert(!objectType.isCategorized);

  /// Java's MigrationRule.changeAppliesToVer: a file of version [pcgVer] is
  /// at or before MAXVER (or a dev version of the same major.minor at or
  /// before MAXDEVVER), and at or after MINVER (and MINDEVVER, within its
  /// major.minor). Java's loader requires MAXVER; a rule without one has no
  /// upper bound here.
  bool changeAppliesToVer(List<int> pcgVer) {
    if (maxVer != null) {
      final maxVerInt = MigrationUtils.convertVersionToNumber(maxVer);
      if (MigrationUtils.compareVersions(pcgVer, maxVerInt) > 0) {
        if (maxDevVer == null) return false;
        final maxDevVerInt = MigrationUtils.convertVersionToNumber(maxDevVer);
        if (MigrationUtils.compareVersions(pcgVer, maxDevVerInt) > 0 ||
            !MigrationUtils.sameMajorMinorVer(pcgVer, maxDevVerInt)) {
          return false;
        }
      }
    }
    if (minVer != null) {
      final minVerInt = MigrationUtils.convertVersionToNumber(minVer);
      if (MigrationUtils.compareVersions(pcgVer, minVerInt) < 0) return false;
      if (minDevVer != null) {
        final minDevVerInt = MigrationUtils.convertVersionToNumber(minDevVer);
        return MigrationUtils.compareVersions(pcgVer, minDevVerInt) >= 0 ||
            !MigrationUtils.sameMajorMinorVer(pcgVer, minDevVerInt);
      }
    }
    return true;
  }
}

/// The type of object this migration rule applies to.
enum ObjectType {
  ability(isCategorized: true),
  equipment(isCategorized: false),
  race(isCategorized: false),
  source(isCategorized: false),
  spell(isCategorized: false);

  final bool isCategorized;
  const ObjectType({required this.isCategorized});
}

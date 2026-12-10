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
// Translation of pcgen.io.migration.AbilityMigration

import 'package:flutter_pcgen/src/core/system/migration_rule.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';

/// Handles migration of ability data between PCG file versions.
class AbilityMigration {
  AbilityMigration._();

  /// Java's AbilityMigration.getNewAbilityKey (PCGVer2Parser, ABILITY
  /// lines): the category and key an ability of [category] / [key] has now,
  /// for a file written by PCGen [pcgVer], by the first ABILITY rule of the
  /// game mode's migration.lst that applies to that version, old key and old
  /// category (case ignored). Unchanged when none does. FP-70; before, the
  /// port kept every key as the file had it ("Crippling Strike" for "Rogue
  /// Talent ~ Crippling Strike").
  static ({String category, String key}) getNewAbilityKey(
      String category, String key, List<int> pcgVer, String gameModeName) {
    final mode = SystemCollections.getGameModeNamed(gameModeName)?.getName() ?? gameModeName;
    for (final rule in SystemCollections.getUnmodifiableMigrationRuleList(mode)) {
      if (rule.objectType != ObjectType.ability) continue;
      if (!rule.changeAppliesToVer(pcgVer)) continue;
      if ((rule.oldKey ?? '').toLowerCase() == key.toLowerCase() &&
          (rule.oldCategory ?? '').toLowerCase() == category.toLowerCase()) {
        return (category: rule.newCategory ?? category, key: rule.newKey ?? key);
      }
    }
    return (category: category, key: key);
  }

  static String migrateAbilityKey(
      String oldKey, List<int> fileVersion) {
    // TODO: implement ability key migration logic
    return oldKey;
  }
}

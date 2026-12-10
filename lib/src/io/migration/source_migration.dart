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
// Translation of pcgen.io.migration.SourceMigration

import 'package:flutter_pcgen/src/core/system/migration_rule.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';

/// Handles migration of source/campaign data between PCG file versions.
class SourceMigration {
  SourceMigration._();

  /// Java's SourceMigration.getNewSourceKey (PCGVer2Parser.getCampaignList):
  /// the key a source has now, for a CAMPAIGN entry [sourceKey] in a file
  /// written by PCGen [pcgVer], by the SOURCE rules of the game mode's
  /// migration.lst. Unchanged when no rule applies. [gameModeName] may be
  /// the game mode's name or its key (a file's GAMEMODE line).
  static String getNewSourceKey(String sourceKey, List<int> pcgVer, String gameModeName) {
    final mode = SystemCollections.getGameModeNamed(gameModeName)?.getName() ?? gameModeName;
    for (final rule in SystemCollections.getUnmodifiableMigrationRuleList(mode)) {
      if (rule.objectType != ObjectType.source) continue;
      if (!rule.changeAppliesToVer(pcgVer)) continue;
      if ((rule.oldKey ?? '').toLowerCase() == sourceKey.toLowerCase()) {
        return rule.newKey ?? sourceKey;
      }
    }
    return sourceKey;
  }

  static String migrateSourceKey(String oldKey, List<int> fileVersion) =>
      getNewSourceKey(oldKey, fileVersion, '*');
}

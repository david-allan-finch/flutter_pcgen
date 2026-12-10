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
// Based on PCGen (pcgen.org)

// FP-53: which installed campaigns a character file's CAMPAIGN lines name.
//
// Java (PCGVer2Parser.getCampaignList -> Globals.getCampaignKeyedSilently)
// finds each campaign by its KEY, ignoring case, and nothing else. The port's
// own older saves wrote display names (e.g. "Dungeons & Dragons Revised
// (v.3.5) System Reference Document" for 3.5 RSRD), so when no key matches,
// a display name is accepted only within the file's game mode and only when
// exactly one campaign there has it. A display name alone never decides:
// Pathfinder 1's "Core Rulebook" and Pathfinder 2's "PF2 - Core Rulebook"
// share the display name "Core Rulebook".

import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/system_collections.dart';
import 'package:flutter_pcgen/src/io/migration/source_migration.dart';

/// The result of matching a file's CAMPAIGN names: [found] in file order
/// (each campaign once), and the names [missing] here, as the file has them.
class CampaignMatch {
  final List<Campaign> found;
  final List<String> missing;
  const CampaignMatch(this.found, this.missing);
}

/// The game modes a campaign declares (its GAMEMODE line).
List<String> campaignGameModes(Campaign c) {
  try {
    return c.getListFor(ListKey.getConstant<String>('GAMEMODES'))?.cast<String>() ?? const [];
  } catch (_) {
    return const [];
  }
}

/// A game mode's key, from its name or key (a file's GAMEMODE line is the
/// key, e.g. Pathfinder_RPG; a campaign's GAMEMODE is the name, e.g.
/// Pathfinder), as DataSet.pcgGameMode: the key, else the name. Lower case.
String gameModeKeyOf(String nameOrKey) =>
    (SystemCollections.getGameModeNamed(nameOrKey)?.getGameModeKey() ?? nameOrKey)
        .toLowerCase();

/// Match [names] (a file's CAMPAIGN lines) of game mode [gameMode] against
/// the installed campaigns [all]. Each name is first passed through the
/// game mode's SOURCE migration rules for the file's PCGen version
/// [pcgVersion], as Java does (PCGVer2Parser.getCampaignList); a file with
/// no VERSION line is 0.0.0, as in Java. Missing names are reported as the
/// file has them.
CampaignMatch matchFileCampaigns(
    Iterable<String> names, String gameMode, List<Campaign> all,
    {List<int> pcgVersion = const [0, 0, 0]}) {
  final found = <Campaign>[];
  final missing = <String>[];
  final mode = gameModeKeyOf(gameMode);
  bool inMode(Campaign c) => campaignGameModes(c).any((m) => gameModeKeyOf(m) == mode);
  for (final raw in names) {
    final name = raw.trim();
    if (name.isEmpty) continue;
    final lower = SourceMigration.getNewSourceKey(name, pcgVersion, gameMode).toLowerCase();
    // 1. By KEY, as Java.
    Campaign? hit = all.where((c) => c.getKeyName().toLowerCase() == lower).firstOrNull;
    // 2. The port's older saves: a display name, unique within the game mode.
    if (hit == null) {
      final byName = all.where((c) => c.getDisplayName().toLowerCase() == lower && inMode(c)).toList();
      if (byName.length == 1) hit = byName.single;
    }
    if (hit == null) {
      missing.add(name);
    } else if (!found.contains(hit)) {
      found.add(hit);
    }
  }
  return CampaignMatch(found, missing);
}

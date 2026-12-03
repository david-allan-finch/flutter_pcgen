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

/// Match [names] (a file's CAMPAIGN lines) of game mode [gameMode] against
/// the installed campaigns [all].
CampaignMatch matchFileCampaigns(
    Iterable<String> names, String gameMode, List<Campaign> all) {
  final found = <Campaign>[];
  final missing = <String>[];
  final mode = gameMode.toLowerCase();
  bool inMode(Campaign c) => campaignGameModes(c).any((m) => m.toLowerCase() == mode);
  for (final raw in names) {
    final name = raw.trim();
    if (name.isEmpty) continue;
    final lower = name.toLowerCase();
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

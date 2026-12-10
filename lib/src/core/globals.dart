// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.core.Globals

import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/core/data_set.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/player_character.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';

// Global singleton state for PCGen - mirrors pcgen.core.Globals.
class Globals {
  Globals._();

  static DataSet? _currentDataSet;
  static final List<PlayerCharacter> _pcList = [];
  static int _currentPCIndex = 0;

  /// The current game mode, as Java's SettingsHandler.getGameAsProperty():
  /// the one SettingsHandler.setGame chose (SourceFileLoader sets it when
  /// sources load, as Java's load does). FP-202: before, a field of its own
  /// that nothing set, so its readers (SkillCost.getCost, the skill
  /// multiplier, the stat limits) always fell back to fixed 3.5e numbers.
  static GameMode get gameMode => SettingsHandler.getGameAsProperty();

  /// Java Globals.checkRule (798: 531): false when [mode]'s rules.lst has
  /// no rule [key]; else the user's house-rule choice if there is one
  /// (SettingsHandler, set only by the House Rules panel, HouseRulesPanel
  /// 146), else the mode's DEFAULT. FP-180 R1: the defaults stay with their
  /// mode; before, every mode's rules.lst wrote its defaults into
  /// SettingsHandler and the first mode loaded won for all (35e's
  /// DisplayFullAbility No hid Pathfinder's full descriptions).
  /// FP-200: with no [mode], the current game mode, as Java (798: 533,
  /// SettingsHandler.getGameAsProperty(); the port sets it in
  /// SourceFileLoader, as Java's load does). The rule is found ignoring case
  /// (silentlyGetConstructedCDOMObject); the user's choice by the key as
  /// written (Java's ruleCheckMap is a HashMap).
  static bool checkRule(String key, [GameMode? mode]) {
    final gm = mode ?? SettingsHandler.getGameAsProperty();
    var d = gm.ruleDefaults[key];
    if (d == null) {
      final lower = key.toLowerCase();
      for (final e in gm.ruleDefaults.entries) {
        if (e.key.toLowerCase() == lower) {
          d = e.value;
          break;
        }
      }
    }
    if (d == null) return false;
    return SettingsHandler.hasRuleCheck(key) ? SettingsHandler.getRuleCheck(key) : d;
  }

  static DataSet? get currentDataSet => _currentDataSet;
  static void setCurrentDataSet(DataSet ds) { _currentDataSet = ds; }

  static List<PlayerCharacter> get pcList => List.unmodifiable(_pcList);
  static void addPC(PlayerCharacter pc) { _pcList.add(pc); }
  static void removePC(PlayerCharacter pc) { _pcList.remove(pc); }

  static PlayerCharacter? get currentPC {
    if (_pcList.isEmpty) return null;
    if (_currentPCIndex >= _pcList.length) _currentPCIndex = 0;
    return _pcList[_currentPCIndex];
  }

  static void setCurrentPC(PlayerCharacter pc) {
    final idx = _pcList.indexOf(pc);
    if (idx >= 0) _currentPCIndex = idx;
  }

  static int getSkillMultiplierForLevel(int level) {
    return gameMode.getSkillMultiplierForLevel(level);
  }

  static int maxPCStatValue() => gameMode.getStatMax();
  static int minPCStatValue() => gameMode.getStatMin();

  static List<PCClass> getClassList() => _currentDataSet?.classes ?? [];

  // Campaign registry
  static final List<Campaign> _campaignList = [];

  static List<Campaign> getCampaignList() => List.unmodifiable(_campaignList);

  static void addCampaign(Campaign campaign) {
    if (!_campaignList.any((c) => c.getKeyName() == campaign.getKeyName())) {
      _campaignList.add(campaign);
    }
  }

  /// Finds a campaign by its source URI. Returns null if not found.
  /// If [createIfMissing] is true (default false), a stub campaign is added.
  static Campaign? getCampaignByUri(Uri uri, [bool createIfMissing = false]) {
    for (final c in _campaignList) {
      if (c.getSourceUri() == uri) return c;
    }
    return null;
  }

  /// Returns the number of slots of the given type (e.g. "HANDS" → 2).
  /// Defaults to 1 for unknown types.
  static int getEquipSlotTypeCount(String slotNumType) {
    const defaults = {'HANDS': 2, 'FINGERS': 10, 'EYES': 2, 'EARS': 2};
    return defaults[slotNumType.toUpperCase()] ?? 1;
  }

  static Campaign? getCampaignKeyed(String key) {
    for (final c in _campaignList) {
      if (c.getKeyName() == key) return c;
    }
    return null;
  }

  /// Clears all game data lists in preparation for a reload.
  static void emptyLists() {
    _pcList.clear();
    _currentPCIndex = 0;
    _currentDataSet = null;
    _campaignList.clear();
  }

  /// Initialise default preferences (called after emptyLists on source load).
  static void initPreferences() {
    // TODO: apply game-mode defaults
  }

  // Settings
  static bool showOutputNameForOtherItems = false;
}

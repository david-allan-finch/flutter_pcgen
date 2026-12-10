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
// Translation of pcgen.core.PCClass

import 'dart:collection';

import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/cdom/inst/pc_class_level.dart';
import 'package:flutter_pcgen/src/util/enumeration/attack_type.dart';
import 'package:flutter_pcgen/src/core/game_mode.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/core/pcobject.dart';
import 'package:flutter_pcgen/src/core/sub_class.dart';
import 'package:flutter_pcgen/src/core/substitution_class.dart';

/// Represents a character class (e.g., Fighter, Wizard, Rogue).
class PCClass extends PObject {
  final SplayTreeMap<int, PCClassLevel> _levelMap = SplayTreeMap();

  String getLocalScopeName() => 'PC.CLASS';

  // ---------------------------------------------------------------------------
  // Level storage
  // ---------------------------------------------------------------------------

  PCClassLevel getOriginalClassLevel(int lvl) {
    if (!_levelMap.containsKey(lvl)) {
      final classLevel = PCClassLevel();
      classLevel.putInt(IntegerKey.level, lvl);
      classLevel.setName('${getDisplayName()}($lvl)');
      classLevel.putString(StringKey.qualifiedKey, getKeyName());
      classLevel.putObject(CDOMObjectKey.tokenParent, this);
      _levelMap[lvl] = classLevel;
    }
    return _levelMap[lvl]!;
  }

  bool hasOriginalClassLevel(int lvl) => _levelMap.containsKey(lvl);

  /// FP-40: the level objects a character with [lvl] levels in this class
  /// has (Java: the PCClassLevels 1..lvl on the PlayerCharacter). Creates
  /// none.
  Iterable<PCClassLevel> levelsUpTo(int lvl) => [
        for (final e in _levelMap.entries)
          if (e.key <= lvl) e.value,
      ];

  /// FP-40: [key]'s list on the class line, then on each level up to [lvl].
  List<T> listUpTo<T>(ListKey<T> key, int lvl) => [
        ...getSafeListFor(key),
        for (final l in levelsUpTo(lvl)) ...l.getSafeListFor(key),
      ];

  Iterable<PCClassLevel> getOriginalClassLevelCollection() =>
      UnmodifiableListView(_levelMap.values.toList());

  /// Java copyLevelsFrom: a clone of each of [cl]'s levels, owned by this
  /// class. The port keeps the CAST/KNOWN tables, level abilities and
  /// spellcaster advancements beside the levels, so they are copied too.
  void copyLevelsFrom(PCClass cl) {
    for (final entry in cl._levelMap.entries) {
      final lvl = entry.value.clone()
        ..putString(StringKey.qualifiedKey, getKeyName())
        ..putObject(CDOMObjectKey.tokenParent, this)
        ..setName('${getDisplayName()}(${entry.key})');
      _levelMap[entry.key] = lvl;
    }
    cl._castSlots.forEach((k, v) => _castSlots[k] = v.toList());
    cl._knownSlots.forEach((k, v) => _knownSlots[k] = v.toList());
    cl._specialtyKnown.forEach((k, v) => _specialtyKnown[k] = v.toList());
    cl._levelAbilities.forEach((k, v) => _levelAbilities[k] = v.toList());
    cl._levelAbilityCategories.forEach((k, v) => _levelAbilityCategories[k] = v.toList());
    cl._spellcasterAdvancements.forEach((k, v) => _spellcasterAdvancements[k] = v.toList());
  }

  void clearClassLevels() => _levelMap.clear();

  // ---------------------------------------------------------------------------
  // Spell slot tables (CAST: and KNOWN: per level)
  // ---------------------------------------------------------------------------

  // Stored as Map<int, List<int>> — level → slots per spell level
  final Map<int, List<int>> _castSlots  = {};
  final Map<int, List<int>> _knownSlots = {};
  // FP-143 part 4: SPECIALTYKNOWN per class level, as Java's
  // ListKey.SPECIALTYKNOWN on the PCClassLevel: one formula per spell level.
  final Map<int, List<String>> _specialtyKnown = {};
  // Abilities granted at each class level: level → [abilityName, ...]
  final Map<int, List<String>> _levelAbilities = {};
  // ADD:SPELLCASTER advancements: level → [spellcasterType, ...]
  // e.g. {1: ['Arcane', 'Divine'], 2: ['Arcane', 'Divine']}
  final Map<int, List<String>> _spellcasterAdvancements = {};

  void setCastSlots(int level, List<int> slots) => _castSlots[level] = slots;
  void setKnownSlots(int level, List<int> slots) => _knownSlots[level] = slots;

  /// Spell slots at [level] (the CAST: table row).
  List<int> getCastSlotsAt(int level) => _castSlots[level] ?? const [];

  /// Spells known at [level] (the KNOWN: table row).
  List<int> getKnownSlotsAt(int level) => _knownSlots[level] ?? const [];

  /// FP-143 part 4: the SPECIALTYKNOWN row set on class level [level]
  /// (Java's SpecialtyknownToken replaces the level's list), or null.
  void setSpecialtyKnown(int level, List<String> formulas) => _specialtyKnown[level] = formulas;
  List<String>? getSpecialtyKnownAt(int level) => _specialtyKnown[level];

  /// The SPECIALTYKNOWN row Java's SpellProgressionCache gives for
  /// [level]: that level's, else the highest set level below it.
  List<String>? specialtyKnownFor(int level) {
    int? key;
    for (final k in _specialtyKnown.keys) {
      if (k <= level && (key == null || k > key)) key = k;
    }
    return key == null ? null : _specialtyKnown[key];
  }

  /// The highest spell level this class casts at class level [clsLevel]:
  /// the last column of its CAST (or KNOWN) row for that level, -1 if none
  /// (FP-26: a level-2 Cleric is offered spell levels 0 and 1 only).
  int maxSpellLevelAt(int clsLevel) {
    int cols(Map<int, List<int>> rows) {
      int? key;
      for (final k in rows.keys) {
        if (k <= clsLevel && (key == null || k > key)) key = k;
      }
      return key == null ? 0 : rows[key]!.length;
    }
    final c = cols(_castSlots), k = cols(_knownSlots);
    return (c > k ? c : k) - 1;
  }

  /// All levels that have CAST data defined.
  List<int> get definedCastLevels => _castSlots.keys.toList()..sort();

  /// Whether this class has any spell progression defined.
  bool get hasSpells => _castSlots.isNotEmpty;

  /// Cumulative spells per day at character level [clsLevel].
  /// Returns the CAST: row for [clsLevel], or empty if none defined.
  List<int> getSpellsPerDayAt(int clsLevel) {
    if (_castSlots.isEmpty) return const [];
    // Find the highest defined level ≤ clsLevel
    int? key;
    for (final k in _castSlots.keys) {
      if (k <= clsLevel && (key == null || k > key)) key = k;
    }
    return key != null ? _castSlots[key]! : const [];
  }

  /// Record that this prestige class advances spellcasting of [type] at [level].
  void addSpellcasterAdvancement(int level, String type) =>
      _spellcasterAdvancements.putIfAbsent(level, () => []).add(type);

  /// Sum of ADD:SPELLCASTER|[type] tokens across levels 1..[atLevel].
  /// Returns count of advancements of each type up to (and including) [atLevel].
  Map<String, int> spellcasterAdvancementTotals(int atLevel) {
    final totals = <String, int>{};
    for (var lvl = 1; lvl <= atLevel; lvl++) {
      for (final type in (_spellcasterAdvancements[lvl] ?? const [])) {
        totals[type] = (totals[type] ?? 0) + 1;
      }
    }
    return totals;
  }

  bool get hasSpellcasterAdvancements => _spellcasterAdvancements.isNotEmpty;

  /// FP-129: the ADD:SPELLCASTER values on class level [level], as written
  /// after `SPELLCASTER|` (a count first when the data gives one: `1|Sorcerer`).
  /// FP-170a: exactly [level]'s line; the facade asks the level's owner.
  List<String> spellcasterAdvancementsAt(int level) =>
      _spellcasterAdvancements[level] ?? const [];

  /// Add an ability name granted at [level], in [category] (the category of
  /// its `ABILITY:<category>|AUTOMATIC|<key>` token).
  void addLevelAbility(int level, String abilityName, [String category = '']) {
    _levelAbilities.putIfAbsent(level, () => []).add(abilityName);
    _levelAbilityCategories.putIfAbsent(level, () => []).add(category);
  }

  final Map<int, List<String>> _levelAbilityCategories = {};

  /// The abilities granted at exactly [level], each with its category
  /// ('' when the token gave none).
  List<({String category, String key})> getAbilityRefsAtLevel(int level) {
    final keys = _levelAbilities[level] ?? const <String>[];
    final cats = _levelAbilityCategories[level] ?? const <String>[];
    return [
      for (var i = 0; i < keys.length; i++)
        (category: i < cats.length ? cats[i] : '', key: keys[i]),
    ];
  }

  /// Ability names granted at exactly [level].
  List<String> getAbilitiesAtLevel(int level) =>
      List.unmodifiable(_levelAbilities[level] ?? const []);

  /// All level→abilities entries.
  Map<int, List<String>> get allLevelAbilities => Map.unmodifiable(_levelAbilities);

  // ---------------------------------------------------------------------------
  // Basic class properties
  // ---------------------------------------------------------------------------

  String? getAbbrev() => getString(StringKey.abbKr);

  /// The class's spell type (FP-68): `FACT:SpellType|Arcane` (or the
  /// SPELLTYPE fact), else Java's "None". Before, it read the CSKILL string
  /// (StringKey.listtype holds that), so every class with class skills was a
  /// "spellcaster" of type "Concentration|Craft|...".
  String getSpellType() {
    try {
      final l = getSafeListFor(ListKey.getConstant<String>('SPELL_TYPE'));
      for (final t in l) {
        final s = t.toString().trim();
        if (s.isNotEmpty) return s;
      }
    } catch (_) {}
    return 'None';
  }

  /// Returns the abbreviated spell base stat (e.g., "INT", "WIS").
  String getSpellBaseStat() {
    final stat = baseSpellStat();
    return stat?.getKeyName() ?? 'None';
  }

  String getBaseStat() => getSpellBaseStat();

  /// FP-132 R2: the class's ISMONSTER token (Java ObjectKey.IS_MONSTER);
  /// null when the class does not set it.
  bool? isMonsterFlag;

  /// Java PCClass.isMonster: the ISMONSTER token if set; else the game
  /// mode's CLASSTYPE named by the class's CLASSTYPE, or by any of its
  /// TYPEs, with ISMONSTER:YES. Every game mode has Monster and Companion
  /// so (miscinfo.lst), so a TYPE:Companion class is a monster class (its
  /// levels are HD). Before, only TYPE Monster counted. [gm] defaults to
  /// the current game mode; one with no CLASSTYPE lines (a bare test game
  /// mode) keeps the old TYPE Monster test.
  bool isMonster([GameMode? gm]) {
    final mon = isMonsterFlag;
    if (mon != null) return mon;
    final g = gm ?? SettingsHandler.getGameAsProperty();
    if (!g.hasClassTypes) return isType('Monster');
    if (g.getClassTypeByName(getClassType())?.isMonster ?? false) return true;
    for (final t in getTrueTypeList(false)) {
      if (g.getClassTypeByName(t)?.isMonster ?? false) return true;
    }
    return false;
  }
  bool hasXPPenalty() => getSafeInt(IntegerKey.levelAdjustment) != 0;

  /// Java: LEVEL_LIMIT is set and is not NO_LEVEL_LIMIT (MAXLEVEL token).
  bool hasMaxLevel() {
    final ll = getInt(IntegerKey.levelLimit);
    return ll != null && ll != -1;
  }
  int getMaxLevel() => getSafeInt(IntegerKey.maxLevel);
  int getLevelLimit() => getSafeInt(IntegerKey.levelLimit);

  String getHD() => getSafeString(StringKey.hdFormula);
  String getClassType() => getSafeString(StringKey.classType);

  /// Spellcasting ability abbreviation from SPELLSTAT token (e.g. 'WIS', 'INT').
  String getSpellStat() => getSafeString(StringKey.spellStat);

  /// Returns the BAB progression type: 'Full', 'ThreeQuarters', 'Half', or '' (unknown).
  String getBabProgression() => getSafeString(StringKey.masterBabFormula);

  /// Returns true if this class has Good (fast) progression for [saveName].
  /// [saveName] is 'Fortitude', 'Reflex', or 'Will'.
  bool isSaveGood(String saveName) {
    final data = getSafeString(StringKey.masterCheckFormula);
    if (data.isEmpty) return false;
    final lower = saveName.toLowerCase();
    for (final entry in data.split(',')) {
      final idx = entry.indexOf(':');
      if (idx < 0) continue;
      if (entry.substring(0, idx).toLowerCase().contains(lower)) {
        return entry.substring(idx + 1) == 'Good';
      }
    }
    return false;
  }
  String getFullKey() => getKeyName();

  /// Returns skill points per level parsed from STARTSKILLPTS token.
  int getSkillPtsPerLevel() {
    try {
      final v = getSafeObject(CDOMObjectKey.getConstant<int>('START_SKILL_PTS'));
      return v as int? ?? 2;
    } catch (_) { return 2; }
  }

  /// Returns the raw CSKILL string (pipe-separated skill names/TYPE= entries).
  String getRawClassSkills() => getSafeString(StringKey.listtype);

  List<String> getTypes() {
    final types = getSafeListFor<dynamic>(ListKey.getConstant<dynamic>('TYPE'));
    return types.map((t) => t.toString()).toList();
  }

  /// Returns the qualified key (used in output).
  String getQualifiedKey() => getKeyName();

  // ---------------------------------------------------------------------------
  // Attack
  // ---------------------------------------------------------------------------

  /// Returns the attack cycle (number of BAB points per extra attack) for
  /// the given attack type. Defaults to the game mode's BAB attack cycle.
  int attackCycle(AttackType at) {
    // TODO: read from ATTACK_CYCLE map token when MapKey.getConstant is available
    return 5; // default: +5/+10/+15 for standard BAB
  }

  /// Returns the base attack bonus for this class at [aPC]'s current level.
  int baseAttackBonus(dynamic aPC) {
    final lvl = (aPC as dynamic).getLevelForClass(this);
    if (lvl == 0) return 0;
    return getBonusTo('COMBAT', 'BASEAB', lvl, aPC).toInt();
  }

  /// Calculates a bonus of type [argType].[argMname] at [asLevel] for [aPC].
  double getBonusTo(String argType, String argMname, int asLevel, dynamic aPC) {
    // TODO: sum bonus objects for this class at the given level
    return 0.0;
  }

  /// Returns the skill points at a given level for [aPC].
  int getSkillPool(dynamic aPC) {
    // TODO: compute from SKILLMULTIPLIER and class skill point token
    return getSafeInt(IntegerKey.bonusClassSkillPoints);
  }

  // ---------------------------------------------------------------------------
  // Spell stat helpers
  // ---------------------------------------------------------------------------

  /// Returns the stat used for learning/casting spells, or null if none.
  PCStat? baseSpellStat() {
    if (getSafeObject(CDOMObjectKey.useSpellSpellStat) as bool? ?? false) return null;
    if (getSafeObject(CDOMObjectKey.casterWithoutSpellStat) as bool? ?? false) return null;
    final ss = getObject(CDOMObjectKey.spellStat);
    if (ss != null) return (ss as dynamic).get() as PCStat?;
    return null;
  }

  /// Returns the stat used for bonus spells.
  PCStat? bonusSpellStat() {
    final hbss = getObject(CDOMObjectKey.hasBonusSpellStat) as bool?;
    if (hbss == null) return baseSpellStat();
    if (hbss) {
      final bssref = getObject(CDOMObjectKey.bonusSpellStat);
      if (bssref != null) return (bssref as dynamic).get() as PCStat?;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // SubClass / SubstitutionClass helpers
  // ---------------------------------------------------------------------------

  SubClass? getSubClassKeyed(String aKey) {
    final subClasses = getListFor<SubClass>(ListKey.getConstant<SubClass>('SUB_CLASS'));
    if (subClasses == null) return null;
    for (final sc in subClasses) {
      if (sc.getKeyName() == aKey) return sc;
    }
    return null;
  }

  SubstitutionClass? getSubstitutionClassKeyed(String aKey) {
    final subs = getListFor<SubstitutionClass>(
        ListKey.getConstant<SubstitutionClass>('SUBSTITUTION_CLASS'));
    if (subs == null) return null;
    for (final sc in subs) {
      if (sc.getKeyName() == aKey) return sc;
    }
    return null;
  }

  void addSubClass(SubClass sc) {
    addToListFor(ListKey.getConstant<SubClass>('SUB_CLASS'), sc);
  }

  void addSubstitutionClass(SubstitutionClass sc) {
    addToListFor(ListKey.getConstant<SubstitutionClass>('SUBSTITUTION_CLASS'), sc);
  }

  // ---------------------------------------------------------------------------
  // Level application
  // ---------------------------------------------------------------------------

  /// Applies a level-up for this class to [aPC].
  bool addLevel(bool argLevelMax, bool bSilent, dynamic aPC,
      {bool isMonsterHD = false}) {
    // TODO: full level application logic (HP, skill points, spell slots, etc.)
    return true;
  }

  void setLevel(int newLevel, dynamic aPC) {
    // TODO: apply level to PC
  }

  int getSkillPointsForLevel(dynamic aPC, PCClassLevel classLevel, int characterLevel) {
    // TODO: compute including INT modifier and multiplier for first level
    return getSafeInt(IntegerKey.bonusClassSkillPoints);
  }

  // ---------------------------------------------------------------------------
  // UDAM (unarmed damage)
  // ---------------------------------------------------------------------------

  String getUdamForLevel(int aLevel, dynamic aPC, bool adjustForPCSize) {
    // TODO: look up from UDAM list
    return '1d3';
  }

  // ---------------------------------------------------------------------------
  // Qualifies
  // ---------------------------------------------------------------------------

  bool qualifies(dynamic aPC, dynamic owner) => true; // TODO: prereq check

  // ---------------------------------------------------------------------------
  // PCC text
  // ---------------------------------------------------------------------------

  String getPCCText() => getKeyName();

  // ---------------------------------------------------------------------------
  // Clone
  // ---------------------------------------------------------------------------

  @override
  PCClass clone() {
    final copy = PCClass();
    copy.setDisplayName(getDisplayName());
    copy.setKeyName(getKeyName());
    // Copy level map entries
    for (final entry in _levelMap.entries) {
      copy._levelMap[entry.key] = entry.value;
    }
    return copy;
  }

  @override
  String toString() => getDisplayName();
}

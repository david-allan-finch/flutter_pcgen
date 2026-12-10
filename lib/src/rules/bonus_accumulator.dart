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

/// Collects ParsedBonus entries from all active character objects and
/// computes final bonus totals by category + target.
///
/// Stacking follows Java's BonusManager (setActiveBonusStack and
/// getActiveBonusForPrefix, pcgen.core.BonusManager:647-744 and :160-195), FP-20:
///   - Each bonus is first cut to an integer (toward zero), except for
///     ITEMWEIGHT, ITEMCOST, ITEMCAPACITY, LOADMULT, FEAT and DAMAGEMULT.
///   - These add up ("stack"): an untyped bonus; a type in the game mode's
///     BONUSSTACKS list; TYPE=X.STACK; TYPE=X.REPLACE; and any negative bonus.
///   - Any other typed bonus: only the highest of that type counts.
///   - Per type X: the X value (highest plus its stacking part) or the summed
///     X.REPLACE value, whichever is larger (or the one that exists), plus the
///     summed X.STACK value.
/// So two classes' TYPE=Base.REPLACE base attack bonuses add up, as in Java.
library;

import 'package:flutter_pcgen/src/core/globals.dart'; // FP-151 G3, FP-180 R1
import 'package:flutter_pcgen/src/rules/formula_evaluator.dart';
import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';
import 'package:flutter_pcgen/src/rules/parsed_choose.dart' show ChooseType;

// ---------------------------------------------------------------------------
// BonusAccumulator
// ---------------------------------------------------------------------------

/// One Java bonus-map key: the highest non-stacking value and the sum of the
/// stacking ones (Java's nonStackMap and stackMap entries for that key).
class _Slot {
  double? highest;
  double stacked = 0;
  double get value => (highest ?? 0) + stacked;
}

/// The three keys Java keeps for one bonus type X: X, X.REPLACE and X.STACK.
class _TypeSlots {
  _Slot? plain, replace, stack;

  /// Java getActiveBonusForPrefix for one type.
  double get total {
    final a = plain?.value, r = replace?.value;
    final double base;
    if (a == null) {
      base = r ?? 0;
    } else if (r == null) {
      base = a;
    } else {
      base = a > r ? a : r;
    }
    return base + (stack?.value ?? 0);
  }
}

class BonusAccumulator {
  // category -> target -> TYPE (upper case) -> the type's slots
  final Map<String, Map<String, Map<String, _TypeSlots>>> _typed = {};

  // category -> target -> sum of untyped bonuses
  final Map<String, Map<String, double>> _untyped = {};

  /// Bonus types that always stack (from game mode BONUSSTACKS).
  /// Populated by [setStackingTypes] from the loaded game mode's miscinfo.lst.
  Set<String> _stackingTypes = {};

  /// FP-87 review R2: Java's Save bonus token makes BONUS:SAVE|ALL (and
  /// BASE.ALL) one bonus to each check at load, so ALL stacks with a
  /// check's own bonus of the same type: Resistance +2 ALL and +3 Fortitude
  /// give Fortitude +3, not +5. Empty: ALL stays its own target.
  List<String> saveChecks = const [];

  /// Load stacking types from a BONUSSTACKS value (dot-separated, e.g.
  /// "Defense.Dodge.Circumstance.NotRanged.NotFlatFooted").
  void setStackingTypes(String bonusStacks) {
    _stackingTypes = bonusStacks
        .split('.')
        .map((s) => s.trim().toUpperCase())
        .where((s) => s.isNotEmpty)
        .toSet();
  }

  void clear() {
    _typed.clear();
    _untyped.clear();
  }

  static const _fractionalPrefixes = [
    'ITEMWEIGHT', 'ITEMCOST', 'ITEMCAPACITY', 'LOADMULT', 'FEAT',
  ];

  /// Add a single evaluated bonus. (FP-20: there is no per-source bucket any
  /// more; REPLACE bonuses from several classes add up by Java's own rule.)
  void add(ParsedBonus bonus, double value, {PrereqContext? prereqCtx}) {
    if (prereqCtx != null && !bonus.checkPrereqs(prereqCtx)) return;

    final cat = bonus.category.toUpperCase();
    final type = bonus.bonusType.toUpperCase();
    final targets = cat == 'SAVE' && saveChecks.isNotEmpty
        ? [
            for (final t in bonus.targets)
              ...switch (t.toUpperCase()) {
                'ALL' => saveChecks,
                'BASE.ALL' => [for (final c in saveChecks) 'BASE.$c'],
                _ => [t],
              },
          ]
        : bonus.targets;
    for (final target in targets) {
      final tgt = target.toUpperCase();
      var v = value;
      final fq = type.isEmpty ? '$cat.$tgt' : '$cat.$tgt:$type';
      if (!_fractionalPrefixes.any(fq.startsWith) && !fq.contains('DAMAGEMULT')) {
        v = v.truncateToDouble();
      }

      if (type.isEmpty) {
        final m = _untyped.putIfAbsent(cat, () => {});
        m[tgt] = (m[tgt] ?? 0) + v;
        continue;
      }
      final slots = _typed
          .putIfAbsent(cat, () => {})
          .putIfAbsent(tgt, () => {})
          .putIfAbsent(type, () => _TypeSlots());
      final slot = switch (bonus.stack) {
        BonusStack.stack => slots.stack ??= _Slot(),
        BonusStack.replace => slots.replace ??= _Slot(),
        BonusStack.normal => slots.plain ??= _Slot(),
      };
      final stacks = bonus.stack != BonusStack.normal ||
          _stackingTypes.contains(type) ||
          v < 0;
      if (stacks) {
        slot.stacked += v;
      } else {
        final h = slot.highest;
        slot.highest = h == null || v > h ? v : h;
      }
    }
  }

  /// Apply all bonuses from [bonuses] using the given contexts.
  void applyAll(
    List<ParsedBonus> bonuses,
    FormulaContext formulaCtx,
    PrereqContext prereqCtx,
  ) {
    for (final bonus in bonuses) {
      if (!bonus.checkPrereqs(prereqCtx)) continue;
      final value = bonus.evaluate(formulaCtx);
      add(bonus, value);
    }
  }

  double _sum(String category, String target,
      {Set<String> exclude = const {}, String? onlyType}) {
    final cat = category.toUpperCase();
    final tgt = target.toUpperCase();
    double sum = 0;
    if (onlyType == null) sum += _untyped[cat]?[tgt] ?? 0;
    final typed = _typed[cat]?[tgt];
    if (typed != null) {
      for (final e in typed.entries) {
        if (onlyType != null && e.key != onlyType) continue;
        if (exclude.contains(e.key)) continue;
        sum += e.value.total;
      }
    }
    return sum;
  }

  /// Total bonus for [category] and [target], by Java's stacking rules.
  double total(String category, String target) => _sum(category, target);

  /// The targets (upper case) that have a bonus of [category] (FP-68: Java's
  /// getExpandedBonusInfo, so a BONUS:MOVEADD makes its movement kind).
  Set<String> targetsOf(String category) {
    final cat = category.toUpperCase();
    return {...?_untyped[cat]?.keys, ...?_typed[cat]?.keys};
  }

  /// Total for a target that may also match 'ALL' (e.g. BONUS:SAVE|ALL|2)
  double totalWithAll(String category, String target) {
    return total(category, target) + total(category, 'ALL');
  }

  /// Total excluding contributions whose type matches any in [excludeTypes].
  /// Used for touch AC (exclude Armor, NaturalArmor, Shield, ArmorEnhancement)
  /// and flat-footed AC (also exclude Dodge).
  double totalExcluding(String category, String target, Set<String> excludeTypes) =>
      _sum(category, target,
          exclude: excludeTypes.map((t) => t.toUpperCase()).toSet());

  /// Integer version (rounds toward zero).
  int totalInt(String category, String target) => total(category, target).truncate();
  int totalIntWithAll(String category, String target) =>
      totalWithAll(category, target).truncate();
  int totalIntExcluding(String category, String target, Set<String> excludeTypes) =>
      totalExcluding(category, target, excludeTypes).truncate();

  /// Total for bonuses of exactly [bonusType] only (case-insensitive), with
  /// its .STACK and .REPLACE parts. Used to retrieve individual AC components
  /// (ARMOR, NATURALARMOR, SHIELD, DEFLECTION) stored as typed COMBAT/AC bonuses.
  double totalOfType(String category, String target, String bonusType) =>
      _sum(category, target, onlyType: bonusType.toUpperCase());

  int totalIntOfType(String category, String target, String bonusType) =>
      totalOfType(category, target, bonusType).truncate();
}

// ---------------------------------------------------------------------------
// CharacterBonusEngine — builds a BonusAccumulator from character state
// ---------------------------------------------------------------------------

/// Lightweight character state needed by the bonus engine.
/// Passed in from CharacterFacadeImpl to avoid circular imports.
class CharacterBonusState {
  /// FP-140: weapon proficiencies and the PREVAR export fallback.
  final PrereqCharacterHooks? hooks;
  final Map<String, int> statMods;
  final Map<String, int> statScores;
  final int totalLevel;
  /// FP-132 R1: Java's HD, the monster class levels (-1: not known).
  final int monsterLevels;
  final Map<String, int> classLevelCounts; // classKey → level count
  final Map<String, double> definedVars;
  final String alignmentKey;
  final String raceKey;
  final List<String> objectTypes;
  final List<String> classSkillNames;
  final Map<String, List<String>> selectedAbilityKeys; // category → keys
  final Map<String, double> skillRanks;
  /// The speeds by kind (FP-84), for PREMOVE and var("MOVE[Walk]"); null
  /// when not known (PREMOVE then passes, MOVE[x] is 0).
  final Map<String, int>? moves;
  /// FP-107: the skill values from the character (the last pass's): the
  /// term `SKILL.<skill>.<prop>` (null for any other term) and
  /// skillinfo(prop, skill).
  final double? Function(String term)? skillTerm;
  final double Function(String prop, String skill)? skillInfo;
  /// FP-115: a skill's total rank for PRESKILL (null: the ranks bought).
  final double Function(String skill)? totalRank;
  /// FP-87: the weapons equipped at a location, for PREEQUIPBOTH and the
  /// others; null when not known (they then pass).
  final List<EquippedWeapon>? Function(String location)? weaponsAt;
  /// FP-105: the current and the base size letters, for PRESIZE and
  /// PREBASESIZE (the size lines' STAT bonuses of a size change). Before,
  /// Medium for both.
  final String sizeKey;
  final String baseSizeKey;
  /// FP-128: the age set index (Java AgeSetFacet) and an age set name's
  /// index, for PREAGESET in a bonus.
  final int ageSetIndex;
  final int Function(String name)? ageSetNamed;

  const CharacterBonusState({
    required this.statMods,
    required this.statScores,
    required this.totalLevel,
    this.monsterLevels = -1,
    required this.classLevelCounts,
    required this.definedVars,
    required this.alignmentKey,
    required this.raceKey,
    required this.objectTypes,
    required this.classSkillNames,
    required this.selectedAbilityKeys,
    required this.skillRanks,
    this.moves,
    this.skillTerm,
    this.skillInfo,
    this.totalRank,
    this.weaponsAt,
    this.hooks,
    this.saveChecks = const [],
    this.sizeKey = 'M',
    this.baseSizeKey = 'M',
    this.ageSetIndex = 0,
    this.ageSetNamed,
    this.ruleCheck,
  });

  /// FP-151 G3: the game mode's rule check for PRERULE (null: the shared one).
  final bool Function(String key)? ruleCheck;

  /// FP-87 review R2: the game mode's checks, for Java's BONUS:SAVE|ALL
  /// ([BonusAccumulator.saveChecks]).
  final List<String> saveChecks;
}

class _PrereqCtx implements PrereqContext {
  // FP-21: no data set here, so PREABILITY TYPE.x finds no types.
  @override
  List<String> abilityTypes(String key, [String? category]) => const [];
  @override
  int countAbilitiesWithFact(String field, String value) => 0;
  // FP-184: no data set here either: no MULT, SERVESAS or choice types.
  @override
  ({bool mult, int select, ChooseType? choose})? abilityChoiceInfo(String key, [String? category]) => null;
  @override
  List<String> servesAsAbilityKeys() => const [];
  @override
  bool? choiceIsType(ChooseType? kind, String choice, String type) => null;

  final CharacterBonusState _state;
  @override final List<String> objectTypes;

  @override
  int get monsterLevels => _state.monsterLevels < 0 ? 0 : _state.monsterLevels; // FP-151 review N1

  @override
  bool ruleCheck(String key) => _state.ruleCheck?.call(key) ?? Globals.checkRule(key);

  _PrereqCtx(this._state, {List<String>? objectTypes})
      : objectTypes = objectTypes ?? const [];

  @override
  List<EquippedWeapon>? weaponsAt(String location) => _state.weaponsAt?.call(location);

  @override String get alignmentKey => _state.alignmentKey;
  @override String get raceKey => _state.raceKey;
  @override int get totalLevel => _state.totalLevel;
  @override List<String> get classSkillNames => _state.classSkillNames;

  @override
  List<String> selectedAbilityKeys([String? category]) {
    if (category == null) {
      return _state.selectedAbilityKeys.values.expand((l) => l).toList();
    }
    return _state.selectedAbilityKeys[category] ?? [];
  }

  @override
  double getVariable(String name) {
    final upper = name.toUpperCase();
    // Stat modifiers
    if (_state.statMods.containsKey(upper)) return _state.statMods[upper]!.toDouble();
    // Stat scores
    if (upper.endsWith('SCORE')) {
      final abb = upper.substring(0, upper.length - 5);
      if (_state.statScores.containsKey(abb)) return _state.statScores[abb]!.toDouble();
    }
    // Named variables
    return _state.definedVars[name] ?? _state.definedVars[upper] ?? 0.0;
  }

  @override
  double getSkillRanks(String skillName) =>
      _state.totalRank?.call(skillName) ?? _state.skillRanks[skillName.toLowerCase()] ?? 0.0;

  @override
  int getStatScore(String statAbb) =>
      _state.statScores[statAbb.toUpperCase()] ?? 10;

  @override String get deityKey => '';
  @override List<String> get domainKeys => const [];
  @override List<String> get languageNames => const [];
  @override List<String> get visionTypes => const [];
  @override List<String> get templateKeys => const [];
  @override List<String> get weaponProficiencies => _state.hooks?.weaponProfs() ?? const [];
  @override bool weaponProfIsType(String prof, String type) =>
      _state.hooks?.weaponProfIsType(prof, type) ?? false;
  @override double? exportVariable(String term) => _state.hooks?.exportVariable(term);
  @override int? baseAttackTotal() => _state.hooks?.baseAttackTotal?.call();
  @override List<String>? deityWeapons() => _state.hooks?.deityWeapons?.call();
  // FP-168: PREGENDER, PREHANDS, PREDEITYALIGN, PRESPELLBOOK.
  @override String? get gender => _state.hooks?.gender?.call();
  @override int? get hands => _state.hooks?.hands?.call();
  @override String? get deityAlignment => _state.hooks?.deityAlignment?.call();
  @override int? spellBookClassCount(bool usesBook) => _state.hooks?.spellBookClassCount?.call(usesBook);
  @override String get sizeKey => _state.sizeKey;
  @override String get baseSizeKey => _state.baseSizeKey;
  @override List<String> get raceTypes => const [];
  @override int get ageSetIndex => _state.ageSetIndex;
  @override int ageSetNamed(String name) => _state.ageSetNamed?.call(name) ?? -1;
  @override Set<String> get knownSpellNamesLower => const {};
  @override String spellSchoolFor(String spellName) => '';
  @override String spellSubSchoolFor(String spellName) => '';
  @override String spellDescriptorFor(String spellName) => '';
  @override String get characterType => 'PC';
  @override String? getFact(String objectType, String fieldName) => null;

  @override
  int? moveOf(String kind) {
    final m = _state.moves;
    if (m == null) return null;
    final k = kind.toUpperCase();
    for (final e in m.entries) {
      if (e.key.toUpperCase() == k) return e.value;
    }
    return 0;
  }
}

class CharacterBonusEngine {
  /// FP-84: the total of [bonuses] to [category]|[target] with the game
  /// mode's stacking, each judged with [objectTypes] as the object's types
  /// (an item's own BONUS:EQMARMOR, as Java Equipment.bonusTo).
  static double itemBonus(
    CharacterBonusState state,
    List<ParsedBonus> bonuses,
    String category,
    String target, {
    List<String> objectTypes = const [],
    String bonusStacks = '',
  }) {
    if (bonuses.isEmpty) return 0;
    final ctx = FormulaContext(
      statMods: state.statMods,
      statScores: state.statScores,
      totalLevel: state.totalLevel,
      monsterLevels: state.monsterLevels,
      classLevels: state.classLevelCounts,
      variables: state.definedVars,
    );
    final acc = BonusAccumulator();
    if (bonusStacks.isNotEmpty) acc.setStackingTypes(bonusStacks);
    acc.applyAll(bonuses, ctx, _PrereqCtx(state, objectTypes: objectTypes));
    return acc.total(category, target);
  }

  /// FP-84: Java's MOVE[x] term (the speed of kind x, 0 for one the
  /// character lacks), as 3.5e Jump's var("MOVE[Walk]") reads it; null for
  /// any other term, or when the speeds are not known.
  static double? moveTerm(Map<String, int>? moves, String term) {
    final m = RegExp(r'^MOVE\[(\w+)\]$', caseSensitive: false).firstMatch(term.trim());
    if (m == null || moves == null) return null;
    final kind = m.group(1)!.toLowerCase();
    for (final e in moves.entries) {
      if (e.key.toLowerCase() == kind) return e.value.toDouble();
    }
    return 0;
  }

  /// Build and return a fully-evaluated [BonusAccumulator] for [state].
  ///
  /// [allBonuses] is every ParsedBonus from every active source object
  /// (race bonuses, class level bonuses, feat bonuses, template bonuses,
  /// equipped item bonuses, etc.).
  static BonusAccumulator compute(
    CharacterBonusState state,
    List<ParsedBonus> allBonuses, {
    String bonusStacks = '',
    List<String>? objectTypes, // FP-121: an item's types, for its bonuses' PRETYPE
  }) {
    final formulaCtx = FormulaContext(
      statMods:    state.statMods,
      statScores:  state.statScores,
      totalLevel:  state.totalLevel,
      monsterLevels: state.monsterLevels,
      classLevels: state.classLevelCounts.map((k, v) => MapEntry(k, v)),
      variables:   state.definedVars,
    );

    final formulaCtxWithCallbacks = FormulaContext(
      statMods:    formulaCtx.statMods,
      statScores:  formulaCtx.statScores,
      totalLevel:  formulaCtx.totalLevel,
      monsterLevels: formulaCtx.monsterLevels,
      classLevels: formulaCtx.classLevels,
      variables:   formulaCtx.variables,
      countFn: (what) {
        final w = what.toUpperCase();
        if (w == 'CLASSES') return state.classLevelCounts.length.toDouble();
        if (w.startsWith('ABILITIES') || w.startsWith('FEATS')) {
          return state.selectedAbilityKeys.values
              .fold<int>(0, (s, l) => s + l.length).toDouble();
        }
        return 0.0;
      },
      skillinfo: (skillName) =>
          state.skillRanks[skillName.toLowerCase()] ?? 0.0,
      skillinfo2: state.skillInfo,
      termFn: (term) => moveTerm(state.moves, term) ?? state.skillTerm?.call(term),
    );

    final prereqCtx = _PrereqCtx(state, objectTypes: objectTypes);
    final acc = BonusAccumulator()..saveChecks = state.saveChecks;
    if (bonusStacks.isNotEmpty) acc.setStackingTypes(bonusStacks);
    acc.applyAll(allBonuses, formulaCtxWithCallbacks, prereqCtx);
    return acc;
  }
}

// Copyright (c) Tom Parker, 2016.
//
// Translation of pcgen.core.character.CompanionMod

import 'package:flutter_pcgen/src/cdom/base/category.dart';
import 'package:flutter_pcgen/src/cdom/base/loadable.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/map_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/pcobject.dart';
import 'package:flutter_pcgen/src/cdom/base/categorized.dart';

/// Represents a companion modifier that can be applied to a companion
/// character based on race or class level of the owner.
///
/// Filled by CompanionModLoader (FP-18/FP-19) with Java's keys. References
/// are kept by key name until the port resolves them.
class CompanionMod extends PObject implements Categorized<CompanionMod> {
  Category<CompanionMod>? _category;

  /// Java MapKey.APPLIED_VARIABLE: FOLLOWER variable name to level.
  static final appliedVariableKey = MapKey.named<String, int>('APPLIED_VARIABLE');

  /// Java MapKey.APPLIED_CLASS: FOLLOWER class to level (by class key here).
  static final appliedClassKey = MapKey.named<String, int>('APPLIED_CLASS');

  /// Java ListKey.APPLIED_RACE: MASTERBONUSRACE races (by race key here).
  static final appliedRaceKey = ListKey.getConstant<dynamic>('APPLIED_RACE');

  /// Java ObjectKey.MOD_CATEGORY: the companion list (the TYPE: of the line,
  /// e.g. Familiar, Animal Companion). Java keeps a CompanionList category;
  /// the port keeps its name.
  static final modCategoryKey = CDOMObjectKey.getConstant<String>('MOD_CATEGORY');

  /// Java ObjectKey.RACETYPE.
  static final raceTypeKey = CDOMObjectKey.getConstant<String>('COMPANIONMOD_RACETYPE');

  /// Java ObjectKey.USE_MASTER_SKILL (read by MasterFacet).
  static final useMasterSkillKey = CDOMObjectKey.getConstant<bool>('USE_MASTER_SKILL');

  /// Java getVariableApplied: the level for a FOLLOWER variable, or -1.
  int getVariableApplied(String varName) => getMapFor(appliedVariableKey)[varName] ?? -1;

  /// Java appliesToRace: whether MASTERBONUSRACE names this race.
  bool appliesToRace(dynamic race) {
    final key = (race.getKeyName() as String).toLowerCase();
    return getSafeListFor<dynamic>(appliedRaceKey).any((r) => r.toString().toLowerCase() == key);
  }

  /// Java getLevelApplied: the level for a FOLLOWER class, or -1.
  int getLevelApplied(dynamic pcClass) {
    final key = (pcClass.getKeyName() as String).toLowerCase();
    var result = -1;
    getMapFor(appliedClassKey).forEach((k, v) {
      if (k.toLowerCase() == key) result = v;
    });
    return result;
  }

  /// The companion list name (Java getCDOMCategory().getKeyName()).
  String? getCompanionList() => getObject(modCategoryKey);

  @override
  Category<CompanionMod>? getCDOMCategory() => _category;

  @override
  void setCDOMCategory(Category<CompanionMod> cat) {
    _category = cat;
  }

  @override
  ClassIdentity<Loadable>? getClassIdentity() =>
      _category as ClassIdentity<Loadable>?;
}

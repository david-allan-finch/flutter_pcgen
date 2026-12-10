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

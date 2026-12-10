// Copyright (c) Thomas Parker, 2012.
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
// Translation of pcgen.cdom.facet.StatBonusFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/bonus/bonus_obj.dart';
import 'package:flutter_pcgen/src/core/bonus/bonus_utilities.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/cdom/facet/bonus_checking_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/stat_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/prerequisite_facet.dart';

/// Calculates bonuses contributed by [PCStat] objects for a Player Character.
class StatBonusFacet {
  late BonusCheckingFacet bonusCheckingFacet;
  late PrerequisiteFacet prerequisiteFacet;
  late StatFacet statFacet;

  /// Returns a map of [BonusObj] → [PCStat] for bonuses of [aType]/[aName]
  /// granted by any stat on the PC.
  Map<BonusObj, PCStat> getBonusListOfType(
      CharID id, String aType, String aName) {
    final result = <BonusObj, PCStat>{};
    for (final stat in statFacet.getSet(id)) {
      final bonuses = BonusUtilities.getBonusFromList(
          stat.getSafeListFor(ListKey.getConstant<BonusObj>('BONUS')),
          aType,
          aName);
      for (final bonus in bonuses) {
        result[bonus] = stat;
      }
    }
    return result;
  }

  /// Returns the aggregate bonus value for [type]/[name] from all stats,
  /// filtered by prerequisites.
  double getStatBonusTo(CharID id, String type, String name) {
    final map = getBonusListOfType(id, type.toUpperCase(), name.toUpperCase());
    map.removeWhere(
        (bonus, stat) => !prerequisiteFacet.qualifies(id, bonus, stat));
    return bonusCheckingFacet.calcBonus(id, map);
  }
}

// Copyright (c) Thomas Parker, 2009.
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
// Translation of pcgen.cdom.facet.CheckBonusFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/bonus/bonus_obj.dart';
import 'package:flutter_pcgen/src/core/bonus/bonus_utilities.dart';
import 'package:flutter_pcgen/src/cdom/facet/bonus_checking_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/check_facet.dart';

/// Calculates bonus values contributed by [PCCheck] objects (save bonus lines).
///
/// @deprecated by STATMODSAVE Code Control
class CheckBonusFacet {
  late BonusCheckingFacet bonusCheckingFacet;
  late CheckFacet checkFacet;

  /// Returns the total bonus from checks for [type]/[name].
  @Deprecated('Replaced by STATMODSAVE Code Control')
  double getCheckBonusTo(CharID id, String type, String name) {
    double bonus = 0;
    final upperType = type.toUpperCase();
    final upperName = name.toUpperCase();
    for (final check in checkFacet.getSet(id)) {
      final tempList = BonusUtilities.getBonusFromList(
          check.getSafeListFor(ListKey.getConstant<BonusObj>('BONUS')),
          upperType,
          upperName);
      if (tempList.isNotEmpty) {
        bonus +=
            bonusCheckingFacet.getAllBonusValues(id, tempList, check.getQualifiedKey());
      }
    }
    return bonus;
  }
}

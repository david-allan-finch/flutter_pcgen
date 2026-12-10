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
// Translation of pcgen.cdom.facet.MasterFacet

import 'package:flutter_pcgen/src/cdom/base/constants.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/character/follower.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_item_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/companion_mod_facet.dart';

/// Tracks the master [Follower] for a companion Player Character, and provides
/// access to companion-modifier formulas from [CompanionModFacet].
class MasterFacet extends AbstractItemFacet<CharID, Follower> {
  late CompanionModFacet companionModFacet;

  /// Returns the MASTER_CHECK_FORMULA from the first matching CompanionMod.
  String getCopyMasterCheck(CharID id) {
    for (final cMod in companionModFacet.getSet(id)) {
      if (cMod.getType().toLowerCase() ==
          get(id)?.getType().getKeyName().toLowerCase()) {
        final formula = cMod.getString(StringKey.masterCheckFormula);
        if (formula != null) return formula;
      }
    }
    return Constants.emptyString;
  }

  /// Returns the MASTER_HP_FORMULA from the first matching CompanionMod.
  String getCopyMasterHP(CharID id) {
    for (final cMod in companionModFacet.getSet(id)) {
      if (cMod.getType().toLowerCase() ==
          get(id)?.getType().getKeyName().toLowerCase()) {
        final formula = cMod.getString(StringKey.masterHpFormula);
        if (formula != null) return formula;
      }
    }
    return Constants.emptyString;
  }

  /// Returns the MASTER_BAB_FORMULA from the first matching CompanionMod.
  String getCopyMasterBAB(CharID id) {
    for (final cMod in companionModFacet.getSet(id)) {
      if (cMod.getType().toLowerCase() ==
          get(id)?.getType().getKeyName().toLowerCase()) {
        final formula = cMod.getString(StringKey.masterBabFormula);
        if (formula != null) return formula;
      }
    }
    return Constants.emptyString;
  }

  /// Returns true if USE_MASTER_SKILL is set for any matching CompanionMod.
  bool getUseMasterSkill(CharID id) {
    for (final cMod in companionModFacet.getSet(id)) {
      if (cMod.getType().toLowerCase() ==
          get(id)?.getType().getKeyName().toLowerCase()) {
        if (cMod.getSafeObject(CDOMObjectKey.getConstant<bool>('USE_MASTER_SKILL')) ==
            true) {
          return true;
        }
      }
    }
    return false;
  }
}

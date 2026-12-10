// Copyright (c) 2010 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.facet.analysis.LoadFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/bonus_checking_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/formula_resolving_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/analysis/total_weight_facet.dart';

/// Calculates load/encumbrance information for a Player Character.
enum Load { light, medium, heavy, overload }

class LoadFacet {
  late FormulaResolvingFacet formulaResolvingFacet;
  late TotalWeightFacet totalWeightFacet;
  late PlayerCharacterTrackingFacet pcFacet;
  late BonusCheckingFacet bonusCheckingFacet;

  /// Returns the Load category for the Player Character.
  Load getLoadType(CharID id) {
    final weight = totalWeightFacet.getTotalWeight(id);
    final maxLoad = getMaxLoad(id);
    if (maxLoad <= 0) return Load.light;
    final dbl = weight / maxLoad;

    // TODO: Requires Globals.checkRule(SYS_LDPACSK) and game mode load multipliers.
    // For now, use simple fractions.
    if (dbl <= 1.0 / 3.0) return Load.light;
    if (dbl <= 2.0 / 3.0) return Load.medium;
    if (dbl <= 1.0) return Load.heavy;
    return Load.overload;
  }

  /// Returns the maximum load (in lbs) for the Player Character.
  double getMaxLoad(CharID id, [double mult = 1.0]) {
    // TODO: Requires game mode LOADSCORE formula, LoadInfo table, and size multiplier.
    return 0.0;
  }
}

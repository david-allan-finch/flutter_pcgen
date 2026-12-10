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
// Translation of pcgen.cdom.facet.analysis.HandsFacet

// @deprecated due to HANDS CodeControl

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';

/// HandsFacet is a Facet that tracks the number of Hands possessed by a Player
/// Character.
///
/// @deprecated due to HANDS CodeControl
@Deprecated('due to HANDS CodeControl')
class HandsFacet {
  dynamic templateFacet;
  dynamic raceFacet;

  /// Returns the number of Hands possessed by the Player Character represented
  /// by the given CharID.
  int getHands(CharID id) {
    final aRace = raceFacet.get(id);
    int hands = 0;
    if (aRace != null) {
      hands = aRace.getSafeInt(IntegerKey.creatureHands) as int? ?? 0;
    }

    // Scan templates for any overrides
    for (final template in templateFacet.getSet(id)) {
      final h = template.get('CREATURE_HANDS') as int?;
      if (h != null) {
        hands = h;
      }
    }
    return hands;
  }

  void setTemplateFacet(dynamic templateFacet) {
    this.templateFacet = templateFacet;
  }

  void setRaceFacet(dynamic raceFacet) {
    this.raceFacet = raceFacet;
  }
}

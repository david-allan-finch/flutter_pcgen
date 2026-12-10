// Copyright (c) Thomas Parker, 2010.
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
// Translation of pcgen.cdom.facet.NaturalEquipSetFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/core/equipment.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/natural_weapon_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';

/// Listens for natural [Equipment] additions and automatically adds them to
/// the PC's default EquipSet.
class NaturalEquipSetFacet
    implements DataFacetChangeListener<CharID, Equipment> {
  late PlayerCharacterTrackingFacet trackingFacet;
  late NaturalWeaponFacet naturalWeaponFacet;

  void init() {
    naturalWeaponFacet.addDataFacetChangeListener(this, priority: 1);
  }

  @override
  void dataAdded(DataFacetChangeEvent<CharID, Equipment> dfce) {
    final pc = trackingFacet.getPC(dfce.getCharID());
    final eSet = pc.getEquipSetByIdPath('0.1');
    if (eSet != null) {
      final eq = dfce.getCDOMObject();
      final es = pc.addEquipToTarget(eSet, null, '', eq, null);
      if (es == null) {
        pc.addEquipToTarget(eSet, null, 'Carried', eq, null);
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, Equipment> dfce) {
    // TODO: establish symmetry for natural equipment removal.
  }
}

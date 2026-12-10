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
// Translation of pcgen.cdom.facet.model.ActiveEqModFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';

// dynamic: EquipmentModifier, EquipmentHead (not yet translated)
// stub: ListKey.EQMOD used to iterate eqmods from an EquipmentHead

/// ActiveEqModFacet tracks the EqMods that are on EquipmentHeads active on
/// the PlayerCharacter.
class ActiveEqModFacet extends AbstractSourcedListFacet<CharID, dynamic>
    implements DataFacetChangeListener<CharID, dynamic> {

  @override
  void dataAdded(DataFacetChangeEvent<CharID, dynamic> dfce) {
    final CharID id = dfce.getCharID();
    final dynamic head = dfce.getCDOMObject();
    // stub: for (EquipmentModifier eqMod in head.getSafeListFor(ListKey.EQMOD)) { add(id, eqMod, head); }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, dynamic> dfce) {
    final CharID id = dfce.getCharID();
    final dynamic head = dfce.getCDOMObject();
    // stub: for (EquipmentModifier eqMod in head.getSafeListFor(ListKey.EQMOD)) { remove(id, eqMod, head); }
  }
}

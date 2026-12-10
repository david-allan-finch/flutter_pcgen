// Copyright (c) Thomas Parker, 2018.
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
// Translation of pcgen.cdom.facet.model.ActiveEqHeadFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';

// dynamic: Equipment, EquipmentHead (not yet translated)

/// ActiveEqHeadFacet tracks the Equipment objects equipped by a Player
/// Character and provides access to their EquipmentHead objects.
class ActiveEqHeadFacet extends AbstractSourcedListFacet<CharID, dynamic>
    implements DataFacetChangeListener<CharID, dynamic> {

  @override
  void dataAdded(DataFacetChangeEvent<CharID, dynamic> dfce) {
    final CharID id = dfce.getCharID();
    final dynamic equipment = dfce.getCDOMObject();
    // stub: for (EquipmentHead head in equipment.getEquipmentHeads()) { add(id, head, equipment); }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, dynamic> dfce) {
    final CharID id = dfce.getCharID();
    final dynamic equipment = dfce.getCDOMObject();
    // stub: for (EquipmentHead head in equipment.getEquipmentHeads()) { remove(id, head, equipment); }
  }
}

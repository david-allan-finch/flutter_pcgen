// Copyright (c) Thomas Parker, 2019.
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
// Translation of pcgen.cdom.facet.analysis.MoveCloneFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';

/// MovementFacet is a Facet that tracks the MoveClone objects that are
/// contained in a Player Character.
class MoveCloneFacet extends AbstractSourcedListFacet
    implements DataFacetChangeListener {
  dynamic consolidationFacet;

  /// Adds to this Facet the MoveClone objects contained within a CDOMObject
  /// granted to the Player Character.
  @override
  void dataAdded(dynamic dfce) {
    final cdo = dfce.getCDOMObject();
    final ml = cdo.getListFor('MOVEMENTCLONE') as List?;
    if (ml != null) {
      addAll(dfce.getCharID() as CharID, ml, cdo);
    }
  }

  /// Removes from this Facet the MoveClone objects contained within a
  /// CDOMObject removed from the Player Character.
  @override
  void dataRemoved(dynamic dfce) {
    removeAllFromSource(dfce.getCharID() as CharID, dfce.getCDOMObject());
  }

  void setConsolidationFacet(dynamic consolidationFacet) {
    this.consolidationFacet = consolidationFacet;
  }

  /// Initializes the connections for MoveCloneFacet to other facets.
  void init() {
    consolidationFacet.addDataFacetChangeListener(this);
  }
}

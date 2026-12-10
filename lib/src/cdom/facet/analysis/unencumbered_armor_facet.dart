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
// Translation of pcgen.cdom.facet.analysis.UnencumberedArmorFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/cdom_object_source_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/analysis/load_facet.dart';

/// Tracks Load values for Unencumbered Armor locked on a Player Character.
class UnencumberedArmorFacet extends AbstractSourcedListFacet<CharID, Load>
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late CDOMObjectSourceFacet cdomSourceFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final cdo = dfce.getCDOMObject();
    final load = cdo.getObject(CDOMObjectKey.getConstant<Load>('UNENCUMBERED_ARMOR'));
    if (load != null) {
      add(dfce.getCharID(), load, cdo);
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    removeAllFromSource(dfce.getCharID(), dfce.getCDOMObject());
  }

  /// Returns the best (highest) Load value that avoids armor encumbrance.
  Load getBestLoad(CharID id) {
    final loadSet = getSet(id);
    if (loadSet.isEmpty) return Load.light;
    return loadSet.reduce((a, b) => a.index > b.index ? a : b);
  }

  /// Returns true if the Player Character can ignore the given Load for armor encumbrance.
  bool ignoreLoad(CharID id, Load load) =>
      getBestLoad(id).index >= load.index;

  void init() {
    cdomSourceFacet.addDataFacetChangeListener(this);
  }
}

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
// Translation of pcgen.cdom.facet.CDOMObjectConsolidationFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/cdom_object_bridge.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';

/// Consolidates all [CDOMObject]s added to a Player Character (from all
/// sources, including Equipment).
///
/// Uses [CDOMObjectBridge] as its underlying data store to break potential
/// listener cycles. If using this facet causes a cycle, use
/// [CDOMObjectSourceFacet] instead — both share the same underlying data.
class CDOMObjectConsolidationFacet
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late CDOMObjectBridge bridgeFacet;

  void add(CharID id, CDOMObject obj, Object source) =>
      bridgeFacet.add(id, obj, source);

  void remove(CharID id, CDOMObject obj, Object source) =>
      bridgeFacet.remove(id, obj, source);

  void addDataFacetChangeListener(
          DataFacetChangeListener<CharID, CDOMObject> listener) =>
      bridgeFacet.addDataFacetChangeListener(listener);

  Set<CDOMObject> getSet(CharID id) => bridgeFacet.getSet(id);

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    add(dfce.getCharID(), dfce.getCDOMObject(), dfce.getSource());
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    remove(dfce.getCharID(), dfce.getCDOMObject(), dfce.getSource());
  }
}

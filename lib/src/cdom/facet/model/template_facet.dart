// Copyright (c) Thomas Parker, 2012.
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
// Translation of pcgen.cdom.facet.model.TemplateFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';

// stub: OutputDB.register("templates", this)
// dynamic: PCTemplate (not yet translated)

/// TemplateFacet tracks all PCTemplates that have been granted to a Player
/// Character. Uses a LinkedHashMap because PCTemplates are order-sensitive.
class TemplateFacet extends AbstractSourcedListFacet<CharID, dynamic>
    implements DataFacetChangeListener<CharID, dynamic> {

  @override
  void dataAdded(DataFacetChangeEvent<CharID, dynamic> dfce) {
    add(dfce.getCharID(), dfce.getCDOMObject(), dfce.getSource());
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, dynamic> dfce) {
    remove(dfce.getCharID(), dfce.getCDOMObject(), dfce.getSource());
  }

  /// Returns an insertion-ordered map for storage.
  /// PCTemplates are order sensitive when applied to a PC.
  @override
  Map<dynamic, Set<Object?>> getComponentMap() {
    return <dynamic, Set<Object?>>{};
    // Note: Dart's regular Map preserves insertion order, equivalent to LinkedHashMap
  }

  void init() {
    // stub: OutputDB.register("templates", this)
  }
}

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
// Translation of pcgen.cdom.facet.SpellProhibitorFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/spell_prohibitor.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_scope_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/class_facet.dart';

/// Tracks [SpellProhibitor] objects for each [PCClass] on a Player Character.
class SpellProhibitorFacet extends AbstractScopeFacet<CharID, PCClass, SpellProhibitor>
    implements DataFacetChangeListener<CharID, PCClass> {
  late ClassFacet classFacet;

  void init() {
    classFacet.addDataFacetChangeListener(this);
  }

  @override
  void dataAdded(DataFacetChangeEvent<CharID, PCClass> dfce) {
    final pcc = dfce.getCDOMObject();
    final id = dfce.getCharID();
    final source = dfce.getSource();
    for (final prohibit in pcc.getSafeListFor(
        ListKey.getConstant<SpellProhibitor>('PROHIBITED_SPELLS'))) {
      add(id, pcc, prohibit, source);
    }
    for (final prohibit in pcc.getSafeListFor(
        ListKey.getConstant<SpellProhibitor>('SPELL_PROHIBITOR'))) {
      add(id, pcc, prohibit, source);
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, PCClass> dfce) {
    removeAllFromSource(dfce.getCharID(), dfce.getCDOMObject());
  }
}

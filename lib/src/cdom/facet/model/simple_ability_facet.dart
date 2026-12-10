// Missing License Header, Copyright 2016 (C) Andrew Maitland <amaitland@users.sourceforge.net>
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
// Translation of pcgen.cdom.facet.model.SimpleAbilityFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';

// dynamic: Ability, CNAbilitySelection (not yet translated)

/// SimpleAbilityFacet tracks Ability objects for a Player Character,
/// populated via CNAbilitySelection events.
class SimpleAbilityFacet extends AbstractListFacet<CharID, dynamic>
    implements DataFacetChangeListener<CharID, dynamic> {

  @override
  void dataAdded(DataFacetChangeEvent<CharID, dynamic> dfce) {
    // stub: add(dfce.getCharID(), dfce.getCDOMObject().getCNAbility().getAbility())
    final dynamic cnAbilitySelection = dfce.getCDOMObject();
    add(dfce.getCharID(), cnAbilitySelection?.getCNAbility()?.getAbility());
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, dynamic> dfce) {
    // stub: remove(dfce.getCharID(), dfce.getCDOMObject().getCNAbility().getAbility())
    final dynamic cnAbilitySelection = dfce.getCDOMObject();
    remove(dfce.getCharID(), cnAbilitySelection?.getCNAbility()?.getAbility());
  }
}

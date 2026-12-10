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
// Translation of pcgen.cdom.facet.DomainSpellListFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/domain_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/spell_list_facet.dart';

/// Tracks the Domain Spell Lists granted to a Player Character via Domain
/// selections.
class DomainSpellListFacet
    implements DataFacetChangeListener<CharID, Domain> {
  late SpellListFacet spellListFacet;
  late DomainFacet domainFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, Domain> dfce) {
    final list = dfce.getCDOMObject()
        .getObject(CDOMObjectKey.getConstant('DOMAIN_SPELLLIST'));
    if (list != null) {
      spellListFacet.add(dfce.getCharID(), list, dfce.getCDOMObject());
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, Domain> dfce) {
    final list = dfce.getCDOMObject()
        .getObject(CDOMObjectKey.getConstant('DOMAIN_SPELLLIST'));
    if (list != null) {
      spellListFacet.remove(dfce.getCharID(), list, dfce.getCDOMObject());
    }
  }
}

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
// Translation of pcgen.cdom.facet.DomainSpellsFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_list.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/core/analysis/domain_application.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/class_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/domain_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';

/// Tracks Domain Spell lists granted to a Player Character via Domain selections.
class DomainSpellsFacet
    extends AbstractSourcedListFacet<CharID, CDOMList<Spell>>
    implements DataFacetChangeListener<CharID, Domain> {
  late PlayerCharacterTrackingFacet trackingFacet;
  late DomainFacet domainFacet;
  late ClassFacet classFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, Domain> dfce) {
    final domain = dfce.getCDOMObject();
    final id = dfce.getCharID();
    final source = domainFacet.getSource(id, domain);
    if (source != null) {
      final classKey = source.getPcclass().getKeyName();
      final domainClass = _getClassKeyed(id, classKey);
      if (domainClass != null) {
        final pc = trackingFacet.getPC(id);
        final maxLevel = pc.getSpellSupport(domainClass).getMaxCastLevel();
        DomainApplication.addSpellsToClassForLevels(
            pc, domain, domainClass, 0, maxLevel);
      }
    }
  }

  PCClass? _getClassKeyed(CharID id, String classKey) {
    for (final aClass in classFacet.getSet(id)) {
      if (aClass.getKeyName().toLowerCase() == classKey.toLowerCase()) {
        return aClass;
      }
    }
    return null;
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, Domain> dfce) {
    // Nothing for now — TODO: make symmetric with dataAdded
  }

  void init() {
    domainFacet.addDataFacetChangeListener(this);
  }
}

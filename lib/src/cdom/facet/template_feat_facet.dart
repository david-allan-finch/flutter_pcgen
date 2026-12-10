// Copyright (c) Thomas Parker, 2014.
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
// Translation of pcgen.cdom.facet.TemplateFeatFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/helper/cn_ability_selection.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/template_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';

/// Tracks CNAbilitySelection objects granted via FEAT tokens on PCTemplates.
class TemplateFeatFacet
    extends AbstractSourcedListFacet<CharID, CNAbilitySelection>
    implements DataFacetChangeListener<CharID, PCTemplate> {
  late TemplateFacet templateFacet;
  late PlayerCharacterTrackingFacet trackingFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, PCTemplate> dfce) {
    final id = dfce.getCharID();
    final source = dfce.getCDOMObject();
    if (!containsFrom(id, source)) {
      final choice = source.getObject(CDOMObjectKey.getConstant('TEMPLATE_FEAT'));
      if (choice != null) {
        final pc = trackingFacet.getPC(id);
        final result = choice.driveChoice(pc);
        choice.act(result, source, pc);
        for (final cas in result) {
          add(id, cas, source);
        }
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, PCTemplate> dfce) {
    final id = dfce.getCharID();
    final source = dfce.getCDOMObject();
    final choice = source.getObject(CDOMObjectKey.getConstant('TEMPLATE_FEAT'));
    if (choice != null) {
      final pc = trackingFacet.getPC(id);
      choice.remove(source, pc);
    }
    removeAllFromSource(id, source);
  }

  void init() {
    templateFacet.addDataFacetChangeListener(this);
  }
}

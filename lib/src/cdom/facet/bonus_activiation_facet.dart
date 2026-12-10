// Copyright (c) Thomas Parker, 2012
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
// Translation of pcgen.cdom.facet.BonusActiviationFacet

// Note: original Java has a typo ("Activiation") preserved for traceability.

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/companion_mod_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/domain_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/race_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/skill_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/template_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';

/// Listens for CDOMObject additions and calls [CDOMObject.activateBonuses] on
/// the Player Character, unless the PC is currently importing.
class BonusActiviationFacet
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late PlayerCharacterTrackingFacet trackingFacet;
  late RaceFacet raceFacet;
  late CompanionModFacet companionModFacet;
  late DomainFacet domainFacet;
  late SkillFacet skillFacet;
  late TemplateFacet templateFacet;

  void init() {
    raceFacet.addDataFacetChangeListener(this, priority: 1000);
    companionModFacet.addDataFacetChangeListener(this, priority: 1000);
    domainFacet.addDataFacetChangeListener(this, priority: 1000);
    skillFacet.addDataFacetChangeListener(this, priority: 1000);
    templateFacet.addDataFacetChangeListener(this, priority: 1000);
  }

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final pc = trackingFacet.getPC(dfce.getCharID());
    if (!pc.isImporting()) {
      dfce.getCDOMObject().activateBonuses(pc);
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    // TODO: consider calling deactivateBonuses for symmetry
  }
}

// Copyright (c) 2010 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.facet.ChooseDriverFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/domain_selection_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/scope_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/scope_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/race_selection_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/template_selection_facet.dart';

/// Drives application/removal of CHOOSE token selections on CDOMObjects.
class ChooseDriverFacet {
  late PlayerCharacterTrackingFacet trackingFacet;
  late RaceSelectionFacet raceSelectionFacet;
  late DomainSelectionFacet domainSelectionFacet;
  late TemplateSelectionFacet templateSelectionFacet;

  late final _Adder _adder;
  late final _Remover _remover;

  ChooseDriverFacet() {
    _adder = _Adder(this);
    _remover = _Remover(this);
  }

  void init() {
    raceSelectionFacet.addScopeFacetChangeListener(1000, _adder);
    domainSelectionFacet.addScopeFacetChangeListener(1000, _adder);
    templateSelectionFacet.addScopeFacetChangeListener(1000, _adder);
    raceSelectionFacet.addScopeFacetChangeListener(1000, _remover);
    domainSelectionFacet.addScopeFacetChangeListener(1000, _remover);
    templateSelectionFacet.addScopeFacetChangeListener(1000, _remover);
  }
}

class _Adder implements ScopeFacetChangeListener<CharID, dynamic, dynamic> {
  final ChooseDriverFacet _parent;
  _Adder(this._parent);

  @override
  void dataAdded(ScopeFacetChangeEvent<CharID, dynamic, dynamic> dfce) {
    final pc = _parent.trackingFacet.getPC(dfce.getCharID());
    if (!pc.isAllowInteraction()) return;
    final obj = dfce.getScope();
    final sel = dfce.getCDOMObject();
    if (obj.hasNewChooseToken()) {
      obj.getChoiceManager(pc)?.applyChoice(pc, obj, sel);
    }
  }

  @override
  void dataRemoved(ScopeFacetChangeEvent<CharID, dynamic, dynamic> dfce) {
    // ignore
  }
}

class _Remover implements ScopeFacetChangeListener<CharID, dynamic, dynamic> {
  final ChooseDriverFacet _parent;
  _Remover(this._parent);

  @override
  void dataAdded(ScopeFacetChangeEvent<CharID, dynamic, dynamic> dfce) {
    // ignore
  }

  @override
  void dataRemoved(ScopeFacetChangeEvent<CharID, dynamic, dynamic> dfce) {
    final pc = _parent.trackingFacet.getPC(dfce.getCharID());
    if (!pc.isAllowInteraction()) return;
    final assoc = dfce.getCDOMObject();
    final cdo = dfce.getScope();
    if (cdo.hasNewChooseToken()) {
      cdo.getChoiceManager(pc)?.removeChoice(pc, cdo, assoc);
    }
  }
}

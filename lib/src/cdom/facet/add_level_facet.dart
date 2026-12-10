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
// Translation of pcgen.cdom.facet.AddLevelFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/pc_template.dart';
import 'package:flutter_pcgen/src/core/settings_handler.dart';
import 'package:flutter_pcgen/src/gui2/ui_property_context.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/template_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';

/// Applies ADDLEVEL token results when a [PCTemplate] is added/removed.
class AddLevelFacet implements DataFacetChangeListener<CharID, PCTemplate> {
  late PlayerCharacterTrackingFacet trackingFacet;
  late TemplateFacet templateFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, PCTemplate> dfce) {
    final template = dfce.getCDOMObject();
    final id = dfce.getCharID();
    final pc = trackingFacet.getPC(id);
    if (!pc.isImporting()) {
      for (final lcf
          in template.getSafeListFor(ListKey.getConstant('ADD_LEVEL'))) {
        _add(lcf.getLevelCount(), lcf.getPCClass(), pc);
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, PCTemplate> dfce) {
    final template = dfce.getCDOMObject();
    final id = dfce.getCharID();
    final pc = trackingFacet.getPC(id);
    final lcfList =
        template.getSafeListFor(ListKey.getConstant('ADD_LEVEL')).toList();
    for (final lcf in lcfList.reversed) {
      _remove(lcf.getLevelCount(), lcf.getPCClass(), pc);
    }
  }

  void _add(dynamic levels, dynamic cl, dynamic pc) {
    _apply(pc, cl, (levels.resolve(pc, '') as num).toInt());
  }

  void _remove(dynamic levels, dynamic cl, dynamic pc) {
    _apply(pc, cl, -(levels.resolve(pc, '') as num).toInt());
  }

  void _apply(dynamic pc, dynamic pcClass, int levels) {
    final tempShowHP = SettingsHandler.getShowHPDialogAtLevelUp();
    SettingsHandler.setShowHPDialogAtLevelUp(false);
    final tempChoicePref = UIPropertyContext.getSingleChoiceAction();
    UIPropertyContext.setSingleChoiceAction(
        UIPropertyContext.chooserSingleChoiceMethodSelectExit);

    pc.incrementClassLevel(levels, pcClass, true, true);

    UIPropertyContext.setSingleChoiceAction(tempChoicePref);
    SettingsHandler.setShowHPDialogAtLevelUp(tempShowHP);
  }

  void init() {
    templateFacet.addDataFacetChangeListener(this);
  }
}

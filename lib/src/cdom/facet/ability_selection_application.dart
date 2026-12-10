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
// Translation of pcgen.cdom.facet.AbilitySelectionApplication

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/helper/cn_ability_selection.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';

/// Applies/removes ability choice selections when CNAbilitySelection objects
/// are added to or removed from a Player Character.
class AbilitySelectionApplication
    implements DataFacetChangeListener<CharID, CNAbilitySelection> {
  late PlayerCharacterTrackingFacet pcFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CNAbilitySelection> dfce) {
    final id = dfce.getCharID();
    final pc = pcFacet.getPC(id);
    final cnas = dfce.getCDOMObject();
    final cna = cnas.getCNAbility();
    final ability = cna.getAbility();
    final selection = cnas.getSelection();
    if (selection != null) {
      final chooseInfo =
          ability.getObject(CDOMObjectKey.getConstant<dynamic>('CHOOSE_INFO'));
      if (chooseInfo != null) {
        _applySelection(pc, chooseInfo, cna, selection);
      }
    }
  }

  void _applySelection(dynamic pc, dynamic chooseInfo, dynamic cna, String selection) {
    // TODO: Requires Globals.getContext() for chooseInfo.decodeChoice()
    final obj = chooseInfo.decodeChoice(null, selection);
    if (obj == null) {
      // Log error: selection does not exist in loaded data
    } else {
      chooseInfo.getChoiceActor().applyChoice(cna, obj, pc);
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CNAbilitySelection> dfce) {
    final id = dfce.getCharID();
    final cnas = dfce.getCDOMObject();
    final pc = pcFacet.getPC(id);
    final cna = cnas.getCNAbility();
    final ability = cna.getAbility();
    final selection = cnas.getSelection();
    if (selection != null) {
      final chooseInfo =
          ability.getObject(CDOMObjectKey.getConstant<dynamic>('CHOOSE_INFO'));
      if (chooseInfo != null) {
        _removeSelection(pc, chooseInfo, cna, selection);
      }
    }
  }

  void _removeSelection(dynamic pc, dynamic chooseInfo, dynamic cna, String selection) {
    // TODO: Requires Globals.getContext() for chooseInfo.decodeChoice()
    final obj = chooseInfo.decodeChoice(null, selection);
    chooseInfo.getChoiceActor().removeChoice(pc, cna, obj);
  }
}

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
// Translation of pcgen.cdom.facet.analysis.ArmorClassFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/prerequisite_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';

/// Calculates the Armor Class (types of armor class) of a Player Character.
/// AC types are defined in the game mode; none are hardcoded here.
class ArmorClassFacet {
  late PrerequisiteFacet prerequisiteFacet;
  late PlayerCharacterTrackingFacet trackingFacet;

  /// Calculates the Armor Class of a certain type.
  @Deprecated('Use bonus system directly')
  int calcACOfType(CharID id, String type) {
    // TODO: Requires game mode ACType add/remove lists and BonusToken lookup.
    // SettingsHandler.getGame().getACTypeAddString(type) / getACTypeRemoveString(type)
    return 0;
  }
}

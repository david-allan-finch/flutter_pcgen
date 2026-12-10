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
// Translation of pcgen.cdom.facet.ClassSpellListFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/spell_list_facet.dart';

/// Manages Spell Lists granted to a Player Character via PCClass SPELLLIST.
class ClassSpellListFacet {
  late PlayerCharacterTrackingFacet trackingFacet;
  late SpellListFacet spellListFacet;

  /// Processes [pcc] and adds appropriate SpellList(s) to the PC.
  void process(CharID id, PCClass pcc) {
    final csc = pcc.getObject(CDOMObjectKey.getConstant('SPELLLIST_CHOICE'));
    if (csc == null) {
      addDefaultSpellList(id, pcc);
    } else {
      final pc = trackingFacet.getPC(id);
      for (final st in csc.driveChoice(pc)) {
        spellListFacet.add(id, st, pcc);
      }
    }
  }

  /// Adds the default SpellList for [pcc] to the Player Character.
  void addDefaultSpellList(CharID id, PCClass pcc) {
    spellListFacet.add(
        id, pcc.getObject(CDOMObjectKey.getConstant('CLASS_SPELLLIST')), pcc);
  }
}

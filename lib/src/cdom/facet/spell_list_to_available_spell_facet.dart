// Copyright (c) 2014 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.facet.SpellListToAvailableSpellFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_list.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/helper/available_spell.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/cdom/facet/available_spell_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/conditionally_available_spell_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/master_available_spell_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/spell_list_facet.dart';

/// Routes spells from master spell lists into [AvailableSpellFacet] (or
/// [ConditionallyAvailableSpellFacet] if they have prerequisites).
class SpellListToAvailableSpellFacet
    implements DataFacetChangeListener<CharID, CDOMList<Spell>> {
  late MasterAvailableSpellFacet masterAvailableSpellFacet;
  late SpellListFacet spellListFacet;
  late ConditionallyAvailableSpellFacet conditionallyAvailableSpellFacet;
  late AvailableSpellFacet availableSpellFacet;

  void _add(CharID id, AvailableSpell as_, Object source) {
    if (as_.hasPrerequisites()) {
      conditionallyAvailableSpellFacet.add(id, as_, source);
    } else {
      availableSpellFacet.add(
          id, as_.getSpelllist(), as_.getLevel(), as_.getSpell(), source);
    }
  }

  void _remove(CharID id, AvailableSpell as_, Object source) {
    if (as_.hasPrerequisites()) {
      conditionallyAvailableSpellFacet.remove(id, as_, source);
    } else {
      availableSpellFacet.remove(
          id, as_.getSpelllist(), as_.getLevel(), as_.getSpell(), source);
    }
  }

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMList<Spell>> dfce) {
    final id = dfce.getCharID();
    final list = dfce.getCDOMObject();
    final spells = masterAvailableSpellFacet.getSet(id.getDatasetID());
    for (final as_ in spells) {
      if (as_.getSpelllist() == list) {
        _add(id, as_, this);
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMList<Spell>> dfce) {
    final id = dfce.getCharID();
    final list = dfce.getCDOMObject();
    final spells = masterAvailableSpellFacet.getSet(id.getDatasetID());
    for (final as_ in spells) {
      if (as_.getSpelllist() == list) {
        _remove(id, as_, this);
      }
    }
  }

  void init() {
    spellListFacet.addDataFacetChangeListener(this);
  }
}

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
// Translation of pcgen.cdom.facet.KnownSpellInputFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_list.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/association_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/helper/available_spell.dart';
import 'package:flutter_pcgen/src/cdom/list/class_spell_list.dart';
import 'package:flutter_pcgen/src/cdom/list/domain_spell_list.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/cdom/facet/cdom_object_consolidation_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/conditionally_known_spell_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/known_spell_facet.dart';

/// Processes KNOWN spell entries on CDOMObjects and routes them to either
/// [KnownSpellFacet] (unconditional) or [ConditionallyKnownSpellFacet]
/// (prerequisite-gated).
class KnownSpellInputFacet
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late ConditionallyKnownSpellFacet conditionallyKnownSpellFacet;
  late KnownSpellFacet knownSpellFacet;
  late CDOMObjectConsolidationFacet consolidationFacet;

  void init() {
    consolidationFacet.addDataFacetChangeListener(this);
  }

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final cdo = dfce.getCDOMObject();
    final id = dfce.getCharID();
    for (final ref in cdo.getModifiedLists()) {
      _processListRef(id, cdo, ref);
    }
  }

  void _processListRef(
      CharID id, CDOMObject cdo, CDOMReference<CDOMList<dynamic>> listref) {
    for (final list in listref.getContainedObjects()) {
      if (list is! ClassSpellList && list is! DomainSpellList) continue;
      final spellList = list as CDOMList<Spell>;
      _processList(id, spellList, listref, cdo);
    }
  }

  void _processList(CharID id, CDOMList<Spell> spellList,
      CDOMReference<CDOMList<dynamic>> listref, CDOMObject cdo) {
    final spellListRef = listref as CDOMReference<CDOMList<Spell>>;
    for (final objref in cdo.getListMods(spellListRef)) {
      for (final apo in cdo.getListAssociations(listref, objref)) {
        final known = apo.getAssociation(AssociationKey.known);
        if (known == null || !known) continue;

        final spells = objref.getContainedObjects();
        final lvl = apo.getAssociation(AssociationKey.spellLevel) as int?;

        if (apo.hasPrerequisites()) {
          final prereqs = apo.getPrerequisiteList();
          for (final spell in spells) {
            final as_ = AvailableSpell(spellList, spell, lvl);
            as_.addAllPrerequisites(prereqs);
            conditionallyKnownSpellFacet.add(id, as_, cdo);
          }
        } else {
          for (final spell in spells) {
            knownSpellFacet.add(id, spellList, lvl ?? 0, spell, cdo);
          }
        }
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final id = dfce.getCharID();
    final source = dfce.getCDOMObject();
    conditionallyKnownSpellFacet.removeAllFromSource(id, source);
    knownSpellFacet.removeAllFromSource(id, source);
  }
}

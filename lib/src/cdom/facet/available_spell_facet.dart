// Copyright (c) Thomas Parker, 2010.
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
// Translation of pcgen.cdom.facet.AvailableSpellFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_list.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/list/class_spell_list.dart';
import 'package:flutter_pcgen/src/cdom/list/domain_spell_list.dart';
import 'package:flutter_pcgen/src/base/util/hash_map_to_list.dart';
import 'package:flutter_pcgen/src/core/spell/spell.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sub_scope_facet.dart';

/// Tracks the spells available to a Player Character keyed by
/// CDOMList<Spell> (spell list) and level.
class AvailableSpellFacet
    extends AbstractSubScopeFacet<CDOMList<Spell>, int, Spell> {
  /// Returns a map of spell list → available levels for [sp] on the PC.
  HashMapToList<CDOMList<Spell>, int> getSpellLevelInfo(CharID id, Spell sp) {
    final levelInfo = HashMapToList<CDOMList<Spell>, int>();

    final listMap = getCache(id)
        as Map<CDOMList<Spell>, Map<int, Map<Spell, Set<Object>>>>?;
    if (listMap == null) return levelInfo;

    for (final listEntry in listMap.entries) {
      final list = listEntry.key;
      if (list is! ClassSpellList && list is! DomainSpellList) continue;

      for (final levelEntry in listEntry.value.entries) {
        final level = levelEntry.key;
        final spellMap = levelEntry.value;
        if (spellMap.containsKey(sp)) {
          levelInfo.addToListFor(list, level);
        } else {
          for (final spell in spellMap.keys) {
            if (spell.getKeyName() == sp.getKeyName()) {
              levelInfo.addToListFor(list, level);
            }
          }
        }
      }
    }
    return levelInfo;
  }
}

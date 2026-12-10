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
// Translation of pcgen.cdom.facet.ConditionalAbilityFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/helper/cn_ability_selection.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_single_source_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/prerequisite_facet.dart';

/// Stores all conditionally-granted [CNAbilitySelection] objects for a Player
/// Character. [ConditionallyGrantedAbilityFacet] determines which are active
/// by checking prerequisites via [PrerequisiteFacet].
class ConditionalAbilityFacet
    extends AbstractSingleSourceListFacet<CNAbilitySelection, Object> {
  late PrerequisiteFacet prerequisiteFacet;

  /// Returns all [CNAbilitySelection] objects the PC currently qualifies for.
  List<CNAbilitySelection> getQualifiedSet(CharID id) {
    final result = <CNAbilitySelection>[];
    final cached = getCachedMap(id);
    if (cached != null) {
      for (final entry in cached.entries) {
        if (prerequisiteFacet.qualifies(id, entry.key, entry.value)) {
          result.add(entry.key);
        }
      }
    }
    return result;
  }

  /// Returns true if the PC currently qualifies for [cas].
  bool isQualified(CharID id, CNAbilitySelection cas) {
    final cached = getCachedMap(id);
    if (cached != null) {
      final source = cached[cas];
      if (source != null) {
        return prerequisiteFacet.qualifies(id, cas, source);
      }
    }
    return false;
  }
}

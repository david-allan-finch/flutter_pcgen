// Copyright (c) Thomas Parker, 2009.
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
// Translation of pcgen.cdom.facet.analysis.RacialSubTypesFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/race_sub_type.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/race_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/template_facet.dart';

/// Tracks the Racial Sub Types of a Player Character.
class RacialSubTypesFacet {
  late TemplateFacet templateFacet;
  late RaceFacet raceFacet;

  /// Returns the collection of Racial Sub Types for the Player Character.
  List<RaceSubType> getRacialSubTypes(CharID id) {
    final racialSubTypes = <RaceSubType>[];
    final race = raceFacet.get(id);
    if (race != null) {
      racialSubTypes.addAll(race.getSafeListFor(
          ListKey.getConstant<RaceSubType>('RACESUBTYPE')));
    }
    final templates = templateFacet.getSet(id);
    if (templates.isNotEmpty) {
      final added = <RaceSubType>[];
      final removed = <RaceSubType>[];
      for (final tmpl in templates) {
        added.addAll(tmpl.getSafeListFor(
            ListKey.getConstant<RaceSubType>('RACESUBTYPE')));
        removed.addAll(tmpl.getSafeListFor(
            ListKey.getConstant<RaceSubType>('REMOVED_RACESUBTYPE')));
      }
      racialSubTypes.addAll(added);
      racialSubTypes.removeWhere(removed.contains);
    }
    return List.unmodifiable(racialSubTypes);
  }

  bool contains(CharID id, RaceSubType subType) =>
      getRacialSubTypes(id).contains(subType);

  int getCount(CharID id) => getRacialSubTypes(id).length;
}

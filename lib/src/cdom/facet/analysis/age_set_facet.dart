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
// Translation of pcgen.cdom.facet.analysis.AgeSetFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/core/age_set.dart';
import 'package:flutter_pcgen/src/core/bio_set.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_item_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/bio_set_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/race_facet.dart';

/// Stores the active [AgeSet] for a Player Character.
class AgeSetFacet extends AbstractItemFacet<CharID, AgeSet>
    implements DataFacetChangeListener<CharID, Object> {
  late RaceFacet raceFacet;
  late BioSetFacet bioSetFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, Object> dfce) {
    update(dfce.getCharID());
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, Object> dfce) {
    update(dfce.getCharID());
  }

  /// Recalculates and stores the current AgeSet for [id].
  void update(CharID id) {
    // TODO: determine age from channel/variable; resolve AgeSet from BioSet
    // For now this is a stub — requires age channel and BioSet lookup
  }

  /// Returns the index of the current AgeSet for [id].
  int getAgeSetIndex(CharID id) {
    final ageSet = get(id);
    if (ageSet == null) return 0;
    final bioSet = bioSetFacet.get(id);
    if (bioSet == null) return 0;
    return bioSet.getAgeSetIndex(ageSet);
  }
}

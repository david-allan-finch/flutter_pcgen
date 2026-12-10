// Copyright (c) Thomas Parker, 2019.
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
// Translation of pcgen.cdom.facet.ScopedDistributionFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/formula/pcgen_scoped.dart';
import 'package:flutter_pcgen/src/cdom/facet/character_consolidation_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/var_scoped_facet.dart';

/// Routes PCGenScoped additions/removals to either [CharacterConsolidationFacet]
/// (for CDOMObjects) or [VarScopedFacet] (for non-CDOMObject PCGenScoped).
class ScopedDistributionFacet
    implements DataFacetChangeListener<CharID, PCGenScoped> {
  late CharacterConsolidationFacet characterConsolidationFacet;
  late VarScopedFacet varScopedFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, PCGenScoped> dfce) {
    if (dfce.getCDOMObject() is CDOMObject) {
      characterConsolidationFacet
          .dataAdded(dfce as DataFacetChangeEvent<CharID, CDOMObject>);
    } else {
      varScopedFacet.dataAdded(dfce);
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, PCGenScoped> dfce) {
    if (dfce.getCDOMObject() is CDOMObject) {
      characterConsolidationFacet
          .dataRemoved(dfce as DataFacetChangeEvent<CharID, CDOMObject>);
    } else {
      varScopedFacet.dataRemoved(dfce);
    }
  }
}

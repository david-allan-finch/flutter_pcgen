// Copyright (c) James Dempsey, 2013.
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
// Translation of pcgen.cdom.facet.analysis.StatMinValueFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/helper/stat_lock.dart';
import 'package:flutter_pcgen/src/core/pc_stat.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/cdom_object_consolidation_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/formula_resolving_facet.dart';

/// Tracks [StatLock] objects that set a minimum value on a PCStat.
class StatMinValueFacet extends AbstractSourcedListFacet<CharID, StatLock>
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late FormulaResolvingFacet formulaResolvingFacet;
  late CDOMObjectConsolidationFacet consolidationFacet;

  void init() {
    consolidationFacet.addDataFacetChangeListener(this);
  }

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final locks = dfce.getCDOMObject()
        .getListFor(ListKey.getConstant<StatLock>('STAT_MINVALUE'));
    if (locks != null) {
      addAll(dfce.getCharID(), locks, dfce.getCDOMObject());
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    removeAllFromSource(dfce.getCharID(), dfce.getCDOMObject());
  }

  /// Returns the maximum of all minimum-value constraints for [stat], or null.
  num? getStatMinValue(CharID id, PCStat stat) {
    final componentMap = getCachedMap(id);
    if (componentMap == null) return null;

    double max = double.negativeInfinity;
    bool hit = false;

    for (final entry in componentMap.entries) {
      final lock = entry.key;
      if (lock.getLockedStat() == stat) {
        for (final source in entry.value) {
          final sourceString =
              source is CDOMObject ? source.getQualifiedKey() : '';
          final val = formulaResolvingFacet.resolve(
              id, lock.getLockValue(), sourceString);
          if (val.toDouble() > max) {
            hit = true;
            max = val.toDouble();
          }
        }
      }
    }
    return hit ? max : null;
  }
}

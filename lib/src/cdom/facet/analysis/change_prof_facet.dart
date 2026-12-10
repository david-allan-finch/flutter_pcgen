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
// Translation of pcgen.cdom.facet.analysis.ChangeProfFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';
import 'package:flutter_pcgen/src/cdom/content/change_prof.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/weapon_prof.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/cdom_object_consolidation_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';

/// Tracks ChangeProf objects that modify weapon proficiency types for a Player Character.
class ChangeProfFacet extends AbstractSourcedListFacet<CharID, ChangeProf>
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late CDOMObjectConsolidationFacet consolidationFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final cdo = dfce.getCDOMObject();
    final list = cdo.getListFor(ListKey.getConstant<ChangeProf>('CHANGEPROF'));
    if (list != null) {
      addAll(dfce.getCharID(), list, cdo);
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    removeAllFromSource(dfce.getCharID(), dfce.getCDOMObject());
  }

  /// Returns the WeaponProfs in the target group, after applying ChangeProf modifications.
  List<WeaponProf> getWeaponProfsInTarget(CharID id, CDOMReference<WeaponProf> master) {
    final type = master.getLSTformat(false);
    if (!type.startsWith('TYPE=')) {
      throw ArgumentError('Cannot get targets for: $type');
    }
    // TODO: Requires Globals.getContext() to resolve all WeaponProfs of the given TYPE.
    final aList = <WeaponProf>[];
    for (final cp in getSet(id)) {
      if (cp.result == master) {
        aList.addAll(cp.source.getContainedObjects());
      }
    }
    return aList;
  }

  void init() {
    consolidationFacet.addDataFacetChangeListener(this);
  }
}

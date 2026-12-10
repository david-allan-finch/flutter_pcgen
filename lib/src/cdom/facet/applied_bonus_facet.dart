// Copyright (c) 2010 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.facet.AppliedBonusFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/bonus/bonus_obj.dart';
import 'package:flutter_pcgen/src/cdom/facet/added_bonus_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/race_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/prerequisite_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/saveable_bonus_facet.dart';

/// Tracks the active [BonusObj] objects on a Player Character, honoring
/// prerequisites. Listens to CDOMObject additions/removals and evaluates
/// BONUS: tokens plus any side-effect bonuses.
class AppliedBonusFacet extends AbstractListFacet<CharID, BonusObj>
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late AddedBonusFacet addedBonusFacet;
  late SaveableBonusFacet saveableBonusFacet;
  late PrerequisiteFacet prerequisiteFacet;
  late RaceFacet raceFacet;

  void init() {
    raceFacet.addDataFacetChangeListener(this);
  }

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final id = dfce.getCharID();
    final cdo = dfce.getCDOMObject();
    _processAdd(id, cdo,
        cdo.getSafeListFor(ListKey.getConstant<BonusObj>('BONUS')));
    _processAdd(id, cdo, addedBonusFacet.getSet(id, cdo).toList());
    _processAdd(id, cdo, saveableBonusFacet.getSet(id, cdo).toList());
  }

  void _processAdd(
      CharID id, CDOMObject cdo, List<BonusObj> bonusList) {
    for (final bonus in bonusList) {
      if (prerequisiteFacet.qualifies(id, bonus, cdo)) {
        add(id, bonus);
      } else {
        remove(id, bonus);
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final id = dfce.getCharID();
    final cdo = dfce.getCDOMObject();
    _processRemove(id,
        cdo.getSafeListFor(ListKey.getConstant<BonusObj>('BONUS')));
    _processRemove(id, addedBonusFacet.getSet(id, cdo).toList());
    _processRemove(id, saveableBonusFacet.getSet(id, cdo).toList());
  }

  void _processRemove(CharID id, List<BonusObj> bonusList) {
    for (final bonus in bonusList) {
      remove(id, bonus);
    }
  }
}

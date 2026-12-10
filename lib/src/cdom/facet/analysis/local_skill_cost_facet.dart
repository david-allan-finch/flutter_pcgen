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
// Translation of pcgen.cdom.facet.analysis.LocalSkillCostFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/base/cdom_reference.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/skill_cost.dart';
import 'package:flutter_pcgen/src/core/domain.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/cdom/inst/pc_class_level.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sub_scope_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/class_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/class_level_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/domain_facet.dart';

/// Tracks local CSKILL/CCSKILL costs assigned per PCClass.
class LocalSkillCostFacet extends AbstractSubScopeFacet<PCClass, SkillCost, Skill>
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late DomainFacet domainFacet;
  late ClassFacet classFacet;
  late ClassLevelFacet classLevelFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final cdo = dfce.getCDOMObject();
    final id = dfce.getCharID();
    final owner = _getOwner(id, cdo);
    if (owner == null) return;

    for (final ref in cdo.getSafeListFor(
        ListKey.getConstant<CDOMReference<Skill>>('LOCALCSKILL'))) {
      for (final sk in ref.getContainedObjects()) {
        add(id, owner, SkillCost.classSkill, sk, cdo);
      }
    }
    for (final ref in cdo.getSafeListFor(
        ListKey.getConstant<CDOMReference<Skill>>('LOCALCCSKILL'))) {
      for (final sk in ref.getContainedObjects()) {
        add(id, owner, SkillCost.crossClass, sk, cdo);
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    removeAllFromSource(dfce.getCharID(), dfce.getCDOMObject());
  }

  PCClass? _getOwner(CharID id, CDOMObject cdo) {
    if (cdo is Domain) {
      return domainFacet.getSource(id, cdo)?.getPcclass();
    } else if (cdo is PCClassLevel) {
      return cdo.getObject(CDOMObjectKey.getConstant('PARENT')) as PCClass?;
    } else if (cdo is PCClass) {
      return cdo;
    }
    return null;
  }
}

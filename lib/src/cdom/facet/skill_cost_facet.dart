// Copyright (c) Thomas Parker, 2012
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
// Translation of pcgen.cdom.facet.SkillCostFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/skill_cost.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sub_scope_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/sub_scope_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/sub_scope_facet_change_listener.dart';

// TODO: wire analysis/input skill cost sub-facets in init() once translated:
//   ListToSkillCostFacet, LocalAddedSkillCostFacet, LocalSkillCostFacet,
//   SkillListToCostFacet, MonCSkillToSkillCostFacet, GlobalToSkillCostFacet.

/// Tracks [SkillCost] assignments for each [Skill]×[PCClass] pair on a PC.
class SkillCostFacet extends AbstractSubScopeFacet<Skill, SkillCost, PCClass>
    implements SubScopeFacetChangeListener<PCClass, SkillCost, Skill> {
  /// Returns the [SkillCost] for [sk] in [aClass] for the PC.
  SkillCost skillCostForPCClass(CharID id, Skill sk, PCClass aClass) {
    if (isClassSkill(id, aClass, sk)) return SkillCost.classSkill;
    if ((sk.getSafeObject(CDOMObjectKey.getConstant('EXCLUSIVE')) as bool? ?? false) &&
        !isCrossClassSkill(id, aClass, sk)) {
      return SkillCost.exclusive;
    }
    return SkillCost.crossClass;
  }

  bool isClassSkill(CharID id, PCClass pcc, Skill skill) =>
      contains(id, skill, SkillCost.classSkill, pcc);

  bool isCrossClassSkill(CharID id, PCClass pcc, Skill skill) =>
      !contains(id, skill, SkillCost.classSkill, pcc) &&
      contains(id, skill, SkillCost.crossClass, pcc);

  @override
  void dataAdded(SubScopeFacetChangeEvent<PCClass, SkillCost, Skill> dfce) {
    add(dfce.getCharID(), dfce.getCDOMObject(), dfce.getScope2(),
        dfce.getScope1(), dfce.getSource());
  }

  @override
  void dataRemoved(SubScopeFacetChangeEvent<PCClass, SkillCost, Skill> dfce) {
    remove(dfce.getCharID(), dfce.getCDOMObject(), dfce.getScope2(),
        dfce.getScope1(), dfce.getSource());
  }
}

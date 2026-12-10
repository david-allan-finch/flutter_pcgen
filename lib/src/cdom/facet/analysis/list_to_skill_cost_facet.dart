// Copyright (c) Thomas Parker, 2014.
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
// Translation of pcgen.cdom.facet.analysis.ListToSkillCostFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/skill_cost.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/cdom/list/class_skill_list.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sub_scope_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/scope_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/scope_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/sub_scope_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/sub_scope_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/skill_list_facet.dart';

/// Maps MONCSKILL/MONCCSKILL skills to SkillCost per PCClass.
class ListToSkillCostFacet extends AbstractSubScopeFacet<PCClass, SkillCost, Skill>
    implements
        ScopeFacetChangeListener<CharID, PCClass, ClassSkillList>,
        SubScopeFacetChangeListener<ClassSkillList, SkillCost, Skill> {
  late SkillListFacet skillListFacet;
  late dynamic listSkillCostFacet;

  @override
  void dataAdded(dynamic dfce) {
    if (dfce is ScopeFacetChangeEvent<CharID, PCClass, ClassSkillList>) {
      final id = dfce.getCharID();
      final pcc = dfce.getScope();
      final skillList = dfce.getCDOMObject();
      for (final sk in listSkillCostFacet.getSet(id, skillList, SkillCost.classSkill)) {
        add(id, pcc, SkillCost.classSkill, sk, pcc);
      }
      for (final sk in listSkillCostFacet.getSet(id, skillList, SkillCost.crossClass)) {
        add(id, pcc, SkillCost.crossClass, sk, pcc);
      }
    } else if (dfce is SubScopeFacetChangeEvent<ClassSkillList, SkillCost, Skill>) {
      final id = dfce.getCharID();
      final skillList = dfce.getScope1();
      final cost = dfce.getScope2();
      final sk = dfce.getCDOMObject();
      for (final cl in skillListFacet.getScopes(id)) {
        if (skillListFacet.contains(id, cl, skillList)) {
          add(id, cl, cost, sk, cl);
        }
      }
    }
  }

  @override
  void dataRemoved(dynamic dfce) {
    if (dfce is ScopeFacetChangeEvent<CharID, PCClass, ClassSkillList>) {
      removeAllFromSource(dfce.getCharID(), dfce.getScope());
    } else if (dfce is SubScopeFacetChangeEvent<ClassSkillList, SkillCost, Skill>) {
      final id = dfce.getCharID();
      final skillList = dfce.getScope1();
      final cost = dfce.getScope2();
      final sk = dfce.getCDOMObject();
      for (final cl in skillListFacet.getScopes(id)) {
        if (skillListFacet.contains(id, cl, skillList)) {
          remove(id, cl, cost, sk, cl);
        }
      }
    }
  }

  void init() {
    skillListFacet.addScopeFacetChangeListener(this);
    listSkillCostFacet.addSubScopeFacetChangeListener(this);
  }
}

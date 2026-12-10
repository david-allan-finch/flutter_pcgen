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
// Translation of pcgen.cdom.facet.analysis.MonCSkillToSkillCostFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/skill_cost.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sub_scope_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/class_facet.dart';

/// Assigns CLASS skill cost to MONCSKILL skills for monster PCClasses.
class MonCSkillToSkillCostFacet extends AbstractSubScopeFacet<PCClass, SkillCost, Skill>
    implements DataFacetChangeListener<CharID, PCClass> {
  late ClassFacet classFacet;
  late dynamic monsterCSkillFacet;

  /// Called when a Skill is added to the monster class skill list.
  void skillAdded(DataFacetChangeEvent<CharID, Skill> dfce) {
    final id = dfce.getCharID();
    final sk = dfce.getCDOMObject();
    final source = dfce.getSource();
    for (final cl in classFacet.getSet(id)) {
      if (cl.isMonster()) {
        add(id, cl, SkillCost.classSkill, sk, source);
      }
    }
  }

  /// Called when a Skill is removed from the monster class skill list.
  void skillRemoved(DataFacetChangeEvent<CharID, Skill> dfce) {
    final id = dfce.getCharID();
    final sk = dfce.getCDOMObject();
    final source = dfce.getSource();
    for (final cl in classFacet.getSet(id)) {
      if (cl.isMonster()) {
        remove(id, cl, SkillCost.classSkill, sk, source);
      }
    }
  }

  @override
  void dataAdded(DataFacetChangeEvent<CharID, PCClass> dfce) {
    final cl = dfce.getCDOMObject();
    if (cl.isMonster()) {
      final id = dfce.getCharID();
      for (final sk in monsterCSkillFacet.getSet(id)) {
        add(id, cl, SkillCost.classSkill, sk, monsterCSkillFacet);
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, PCClass> dfce) {
    final cl = dfce.getCDOMObject();
    if (cl.isMonster()) {
      final id = dfce.getCharID();
      for (final sk in monsterCSkillFacet.getSet(id)) {
        remove(id, cl, SkillCost.classSkill, sk, monsterCSkillFacet);
      }
    }
  }
}

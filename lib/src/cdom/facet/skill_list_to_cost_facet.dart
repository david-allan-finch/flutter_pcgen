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
// Translation of pcgen.cdom.facet.SkillListToCostFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/skill_cost.dart';
import 'package:flutter_pcgen/src/cdom/list/class_skill_list.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sub_scope_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/scope_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/scope_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/master_skill_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/skill_list_facet.dart';

/// Maps Skills from ClassSkillList objects to their SkillCost for each PCClass.
class SkillListToCostFacet extends AbstractSubScopeFacet<PCClass, SkillCost, Skill>
    implements ScopeFacetChangeListener<CharID, PCClass, ClassSkillList> {
  late SkillListFacet skillListFacet;
  late MasterSkillFacet masterSkillFacet;

  @override
  void dataAdded(ScopeFacetChangeEvent<CharID, PCClass, ClassSkillList> dfce) {
    final id = dfce.getCharID();
    final skillList = dfce.getCDOMObject();
    final set = masterSkillFacet.getSet(id.getDatasetID(), skillList);
    if (set != null) {
      final pcc = dfce.getScope();
      for (final s in set) {
        add(id, pcc, SkillCost.classSkill, s, skillList);
      }
    }
  }

  @override
  void dataRemoved(
      ScopeFacetChangeEvent<CharID, PCClass, ClassSkillList> dfce) {
    removeAllFromSource(dfce.getCharID(), dfce.getCDOMObject());
  }

  void init() {
    skillListFacet.addScopeFacetChangeListener(this);
  }
}

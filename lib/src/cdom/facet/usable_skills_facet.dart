// Copyright (c) Thomas Parker, 2012-14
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
// Translation of pcgen.cdom.facet.UsableSkillsFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/skill_cost.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/core/skill.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_sourced_list_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/sub_scope_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/sub_scope_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/skill_cost_facet.dart';

/// Tracks non-exclusive use-untrained skills (CLASS or CROSSCLASS for any PCClass).
class UsableSkillsFacet extends AbstractSourcedListFacet<CharID, Skill>
    implements SubScopeFacetChangeListener<Skill, SkillCost, PCClass> {
  late SkillCostFacet skillCostFacet;

  @override
  void dataAdded(SubScopeFacetChangeEvent<Skill, SkillCost, PCClass> dfce) {
    final sk = dfce.getScope1();
    if (sk.getSafeObject(CDOMObjectKey.getConstant('USE_UNTRAINED')) == true) {
      add(dfce.getCharID(), sk, dfce.getSource());
    }
  }

  @override
  void dataRemoved(SubScopeFacetChangeEvent<Skill, SkillCost, PCClass> dfce) {
    final id = dfce.getCharID();
    final sk = dfce.getScope1();
    if (sk.getSafeObject(CDOMObjectKey.getConstant('USE_UNTRAINED')) == true &&
        !skillCostFacet.containsFor(id, sk)) {
      remove(id, sk, dfce.getSource());
    }
  }

  void init() {
    skillCostFacet.addSubScopeFacetChangeListener(this);
  }
}

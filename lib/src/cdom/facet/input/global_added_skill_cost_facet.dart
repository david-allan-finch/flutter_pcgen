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
// Translation of pcgen.cdom.facet.input.GlobalAddedSkillCostFacet

// Translated from PCGen Java source to Dart.
// Source: pcgen/cdom/facet/input/GlobalAddedSkillCostFacet.java

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_scope_facet.dart';

/// GlobalAddedSkillCostFacet stores the Global SkillCost values as applied by
/// CSKILL:%LIST and CCSKILL:%LIST.
///
/// Parameterized as: id=CharID, scope=SkillCost, value=Skill
class GlobalAddedSkillCostFacet extends AbstractScopeFacet<CharID, dynamic, dynamic> {}

// Copyright (c) Thomas Parker, 2014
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
// Translation of pcgen.cdom.facet.ModifierFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/formula/pcgen_scoped.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/var_scoped_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/scope_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/solver_manager_facet.dart';

/// Processes MODIFY: entries on CDOMObjects and applies them to the solver system.
class ModifierFacet implements DataFacetChangeListener<CharID, PCGenScoped> {
  late ScopeFacet scopeFacet;
  late VarScopedFacet varScopedFacet;
  late SolverManagerFacet solverManagerFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, PCGenScoped> dfce) {
    final id = dfce.getCharID();
    final obj = dfce.getCDOMObject();
    final modifiers = obj.getModifierArray();
    if (modifiers.isNotEmpty) {
      final inst = scopeFacet.get(id, obj);
      for (final vm in modifiers) {
        solverManagerFacet.addModifier(id, vm, obj, vm.getModifier(), inst);
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, PCGenScoped> dfce) {
    final id = dfce.getCharID();
    final obj = dfce.getCDOMObject();
    final modifiers = obj.getModifierArray();
    if (modifiers.isNotEmpty) {
      final inst = scopeFacet.get(id, obj);
      for (final vm in modifiers) {
        solverManagerFacet.removeModifier(id, vm, obj, vm.getModifier(), inst);
      }
    }
  }

  void init() {
    varScopedFacet.addDataFacetChangeListener(this);
  }
}

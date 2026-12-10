// Copyright (c) Thomas Parker, 2015.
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
// Translation of pcgen.cdom.facet.SolverManagerFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_item_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/scope_facet.dart';

/// Stores the SolverManager for each Player Character (formula solver system).
class SolverManagerFacet extends AbstractItemFacet<CharID, dynamic> {
  late ScopeFacet scopeFacet;

  /// Adds a modifier to the solver and returns whether a solve was triggered.
  bool addModifier(CharID id, dynamic vm, dynamic thisValue, dynamic modifier,
      dynamic source) {
    final scope = scopeFacet.get(id, thisValue);
    // Variable ID resolution requires LoadContext — stub for now
    // TODO: wire through LoadContextFacet when available
    return get(id)?.addModifierAndSolve(null, modifier, source) ?? false;
  }

  /// Removes a modifier from the solver.
  void removeModifier(CharID id, dynamic vm, dynamic thisValue, dynamic modifier,
      dynamic source) {
    final scope = scopeFacet.get(id, thisValue);
    // TODO: wire through LoadContextFacet when available
    get(id)?.removeModifier(null, modifier, source);
  }
}

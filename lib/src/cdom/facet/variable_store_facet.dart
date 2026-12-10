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
// Translation of pcgen.cdom.facet.VariableStoreFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/formula/monitorable_variable_store.dart';
import 'package:flutter_pcgen/src/formula/base/variable_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_item_facet.dart';

/// Stores the [MonitorableVariableStore] (results of the new formula system
/// calculations) for each Player Character identified by a [CharID].
class VariableStoreFacet
    extends AbstractItemFacet<CharID, MonitorableVariableStore> {
  // TODO: wire LoadContextFacet for default value lookup when variable is absent.

  /// Returns the value of [varID] for the PC, or null if not yet calculated.
  T? getValue<T>(CharID id, VariableID<T> varID) {
    return get(id)?.get(varID);
  }

  @override
  void copyContents(CharID source, CharID copy) {
    final obj = get(source);
    if (obj != null) {
      final replacement = MonitorableVariableStore();
      replacement.importFrom(obj);
      setCache(copy, replacement);
    }
  }
}

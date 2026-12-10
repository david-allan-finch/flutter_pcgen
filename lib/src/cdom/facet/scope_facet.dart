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
// Translation of pcgen.cdom.facet.ScopeFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_item_facet.dart';

/// Stores the ScopeInstanceFactory for each Player Character, providing
/// ScopeInstance lookups for the formula solver system.
class ScopeFacet extends AbstractItemFacet<CharID, dynamic> {
  /// Returns the global ScopeInstance for this character.
  dynamic getGlobalScope(CharID id) {
    return get(id)?.getGlobalInstance('PC');
  }

  /// Returns the ScopeInstance for [vs] on the given character.
  dynamic get(CharID id, [dynamic vs]) {
    if (vs == null) return super.get(id);
    final factory = super.get(id);
    if (factory == null) return null;
    var localName = vs.getLocalScopeName();
    dynamic active = vs;
    while (localName == null) {
      final parent = active.getVariableParent();
      if (parent == null) {
        return factory.getGlobalInstance('PC');
      }
      active = parent;
      localName = active.getLocalScopeName();
    }
    return factory.get(localName, active);
  }
}

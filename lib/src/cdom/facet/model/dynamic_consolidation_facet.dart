// Copyright (c) 2016 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.facet.model.DynamicConsolidationFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_scope_facet_consolidator.dart';

// dynamic: Category<Dynamic>, Dynamic (not yet translated)

/// DynamicConsolidationFacet consolidates scope-facet change events for
/// Dynamic objects (keyed by Category<Dynamic>) into a flat list.
class DynamicConsolidationFacet
    extends AbstractScopeFacetConsolidator<dynamic, dynamic> {
  // No additional members - all behaviour from AbstractScopeFacetConsolidator
}

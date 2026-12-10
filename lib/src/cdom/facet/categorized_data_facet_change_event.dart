// CategorisedDataFacetChangeEvent.java Copyright James Dempsey, 2012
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
// Translation of pcgen.cdom.facet.CategorizedDataFacetChangeEvent

import 'package:flutter_pcgen/src/cdom/base/category.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/nature.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';

/// A DataFacetChangeEvent that also carries the category and nature of the change.
/// Typically used for Ability add/remove events.
class CategorizedDataFacetChangeEvent<IDT, T> extends DataFacetChangeEvent<IDT, T> {
  final Category category;
  final Nature nature;

  CategorizedDataFacetChangeEvent(
    super.id,
    super.cdo,
    super.source,
    super.type,
    this.category,
    this.nature,
  );
}

// Copyright (c) Thomas Parker, 2018.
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
// Translation of pcgen.cdom.facet.LoadContextFacet

import 'package:flutter_pcgen/src/cdom/enumeration/data_set_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_item_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/data_set_initialization_facet.dart';

/// Stores the LoadContext (weak reference) for each DataSetID.
class LoadContextFacet extends AbstractItemFacet<DataSetID, dynamic>
    implements DataSetInitializedFacet {
  late DataSetInitializationFacet datasetInitializationFacet;

  @override
  void initialize(dynamic context) {
    set(context.getDataSetID(), context);
  }

  void init() {
    datasetInitializationFacet.addDataSetInitializedFacet(this);
  }
}

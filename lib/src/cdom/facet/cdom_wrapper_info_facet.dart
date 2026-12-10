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
// Translation of pcgen.cdom.facet.CDOMWrapperInfoFacet

// Output-layer facet — stores Freemarker/output actors for a DataSetID.

import 'package:flutter_pcgen/src/cdom/enumeration/data_set_id.dart';
import 'package:flutter_pcgen/src/cdom/facet/data_set_initialization_facet.dart';

/// Stores output actors (for template rendering) indexed by DataSetID.
/// This is an output-layer concern; not yet fully implemented.
class CDOMWrapperInfoFacet implements DataSetInitializedFacet {
  late DataSetInitializationFacet datasetInitializationFacet;

  final Map<DataSetID, Map<Type, List<dynamic>>> _actorMap = {};

  @override
  void initialize(dynamic context) {
    // TODO: populate output actors for Freemarker/template rendering
  }

  void init() {
    datasetInitializationFacet.addDataSetInitializedFacet(this);
  }
}

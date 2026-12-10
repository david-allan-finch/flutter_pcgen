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
// Translation of pcgen.cdom.facet.EquipmentTypeFacet

import 'package:flutter_pcgen/src/cdom/enumeration/data_set_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/type.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_list_facet.dart';

// TODO: wire DataSetInitializationFacet.addDataSetInitializedFacet once translated.
// TODO: implement initialize(LoadContext) once LoadContext is translated.

/// Tracks all [Type] tags present on any [Equipment] object in a dataset.
///
/// Populated at dataset load time via [initialize].
class EquipmentTypeFacet extends AbstractListFacet<DataSetID, Type> {
  // DataSetInitializationFacet not yet translated; init() wired manually.
  void init() {
    // datasetInitializationFacet.addDataSetInitializedFacet(this);
  }
}

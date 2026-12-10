// Copyright 2014 (C) Thomas Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.facet.HiddenTypeFacet

import 'package:flutter_pcgen/src/cdom/enumeration/data_set_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/type.dart';
import 'package:flutter_pcgen/src/core/campaign.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_scope_facet.dart';

// TODO: wire DataSetInitializationFacet.addDataSetInitializedFacet once translated.
// TODO: implement initialize(LoadContext) once LoadContext is translated.

/// Tracks [Type] values that are hidden from the user for various object
/// classes (Equipment, Ability, Skill), keyed by [DataSetID] and class token.
class HiddenTypeFacet extends AbstractScopeFacet<DataSetID, String, Type> {
  void init() {
    // datasetInitializationFacet.addDataSetInitializedFacet(this);
  }

  /// Loads hidden types from [campaign] into [id].
  void loadCampaignHiddenTypes(DataSetID id, Campaign campaign) {
    _loadHiddenTypes(
        id, 'EQUIPMENT', ListKey.getConstant<String>('HIDDEN_Equipment'), campaign);
    _loadHiddenTypes(
        id, 'ABILITY', ListKey.getConstant<String>('HIDDEN_Ability'), campaign);
    _loadHiddenTypes(
        id, 'SKILL', ListKey.getConstant<String>('HIDDEN_Skill'), campaign);
    for (final sub in campaign.getSubCampaigns()) {
      loadCampaignHiddenTypes(id, sub);
    }
  }

  void _loadHiddenTypes(
      DataSetID id, String classKey, ListKey<String> listKey, Campaign c) {
    for (final s in c.getSafeListFor(listKey)) {
      add(id, classKey, Type.getConstant(s), c);
    }
  }
}

// Copyright (c) Thomas Parker, 2010.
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
// Translation of pcgen.cdom.facet.analysis.FollowerOptionFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/facet/base/abstract_storage_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/cdom_object_consolidation_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';

/// Tracks FollowerOption objects (COMPANIONLIST token) for a Player Character.
///
/// Cache: Map<String (list name, case-insensitive), Map<FollowerOption (identity), Set<CDOMObject (identity)>>>
class FollowerOptionFacet extends AbstractStorageFacet<CharID>
    implements DataFacetChangeListener<CharID, CDOMObject> {
  late CDOMObjectConsolidationFacet consolidationFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final cdo = dfce.getCDOMObject();
    final lists = cdo.getListFor(ListKey.getConstant<dynamic>('COMPANIONLIST'));
    if (lists != null) {
      for (final fo in lists) {
        _add(dfce.getCharID(), fo, cdo);
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    _removeAll(dfce.getCharID(), dfce.getCDOMObject());
  }

  void _add(CharID id, dynamic fo, CDOMObject cdo) {
    final name = (fo.listRef.getName() as String).toLowerCase();
    final foMap = _getConstructingCachedMap(id, name);
    foMap.putIfAbsent(fo, () => <CDOMObject>{}).add(cdo);
  }

  void _removeAll(CharID id, CDOMObject source) {
    final componentMap = _getCachedMap(id);
    if (componentMap == null) return;
    componentMap.removeWhere((name, foMap) {
      foMap.removeWhere((fo, sources) {
        sources.remove(source);
        return sources.isEmpty;
      });
      return foMap.isEmpty;
    });
  }

  /// Returns all FollowerOption objects for a given companion list name.
  Set<dynamic> getFollowerOptions(CharID id, String companionListName) {
    final componentMap = _getCachedMap(id);
    if (componentMap == null) return {};
    return componentMap[companionListName.toLowerCase()]?.keys.toSet() ?? {};
  }

  /// Returns all FollowerOption objects for the Player Character.
  Set<dynamic> getAllFollowerOptions(CharID id) {
    final componentMap = _getCachedMap(id);
    if (componentMap == null) return {};
    return {
      for (final foMap in componentMap.values) ...foMap.keys
    };
  }

  Map<String, Map<dynamic, Set<CDOMObject>>>? _getCachedMap(CharID id) =>
      getCache(id) as Map<String, Map<dynamic, Set<CDOMObject>>>?;

  Map<dynamic, Set<CDOMObject>> _getConstructingCachedMap(CharID id, String name) {
    var componentMap = _getCachedMap(id);
    if (componentMap == null) {
      componentMap = {};
      setCache(id, componentMap);
    }
    return componentMap.putIfAbsent(name, () => {});
  }

  @override
  void copyContents(CharID source, CharID copy) {
    final cm = _getCachedMap(source);
    if (cm != null) {
      for (final entry in cm.entries) {
        for (final foEntry in entry.value.entries) {
          for (final cdo in foEntry.value) {
            _add(copy, foEntry.key, cdo);
          }
        }
      }
    }
  }

  void init() {
    consolidationFacet.addDataFacetChangeListener(this);
  }
}

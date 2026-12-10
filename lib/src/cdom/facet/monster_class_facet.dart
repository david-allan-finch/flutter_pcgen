// Copyright (c) Thomas Parker, 2012.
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
// Translation of pcgen.cdom.facet.MonsterClassFacet

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/cdom/facet/analysis/level_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_event.dart';
import 'package:flutter_pcgen/src/cdom/facet/event/data_facet_change_listener.dart';
import 'package:flutter_pcgen/src/cdom/facet/formula_resolving_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/level_info_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/class_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/race_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/player_character_tracking_facet.dart';

/// Applies MONSTERCLASS levels when a CDOMObject is added/removed from a PC.
class MonsterClassFacet implements DataFacetChangeListener<CharID, CDOMObject> {
  late LevelFacet levelFacet;
  late ClassFacet classFacet;
  late FormulaResolvingFacet formulaResolvingFacet;
  late LevelInfoFacet levelInfoFacet;
  late RaceFacet raceFacet;
  late PlayerCharacterTrackingFacet trackingFacet;

  @override
  void dataAdded(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final id = dfce.getCharID();
    final cdo = dfce.getCDOMObject();

    // Preserve and remove existing class data
    final ci = classFacet.removeAllClasses(id);

    // Remove saved monster level info
    for (int i = levelInfoFacet.getCount(id) - 1; i >= 0; --i) {
      final pli = levelInfoFacet.get(id, i);
      final classKeyName = pli.getClassKeyName();
      final aClass = _findClass(classKeyName);
      if (aClass != null && aClass.isMonster()) {
        levelInfoFacet.remove(id, pli);
      }
    }

    final pc = trackingFacet.getPC(id);
    final existingLevelInfo = levelInfoFacet.getSet(id).toList();
    levelInfoFacet.removeAll(id);

    // Add monster class levels first (before existing levels)
    if (!pc.isImporting()) {
      final lcf = cdo.getObject(CDOMObjectKey.getConstant('MONSTER_CLASS'));
      if (lcf != null) {
        final levelCount =
            formulaResolvingFacet.resolve(id, lcf.getLevelCount(), '').toInt();
        pc.incrementClassLevel(levelCount, lcf.getPCClass(), true);
      }
    }
    levelInfoFacet.addAll(id, existingLevelInfo);

    // Re-add existing non-monster classes and recalculate skill points
    if (!pc.isImporting() && ci != null && !ci.isEmpty) {
      int totalLevels = levelFacet.getTotalLevels(id);
      for (final pcClass in ci.getClassSet()) {
        if (!pcClass.isMonster()) {
          classFacet.addClass(id, pcClass);
          final cLevels = ci.getLevel(pcClass);
          classFacet.setLevel(id, pcClass, cLevels);
          pc.setSkillPool(pcClass, 0);
          int cMod = 0;
          for (int j = 0; j < cLevels; ++j) {
            cMod += pc.recalcSkillPointMod(pcClass, ++totalLevels);
          }
          pc.setSkillPool(pcClass, cMod);
        }
      }
    }
  }

  @override
  void dataRemoved(DataFacetChangeEvent<CharID, CDOMObject> dfce) {
    final cdo = dfce.getCDOMObject();
    final lcf = cdo.getObject(CDOMObjectKey.getConstant('MONSTER_CLASS'));
    if (lcf != null) {
      final id = dfce.getCharID();
      final levelCount =
          formulaResolvingFacet.resolve(id, lcf.getLevelCount(), '').toInt();
      final pc = trackingFacet.getPC(id);
      pc.incrementClassLevel(-levelCount, lcf.getPCClass(), true);
    }
  }

  PCClass? _findClass(String key) {
    // Placeholder — needs Globals.getContext() equivalent
    return null;
  }

  void init() {
    raceFacet.addDataFacetChangeListener(this);
  }
}

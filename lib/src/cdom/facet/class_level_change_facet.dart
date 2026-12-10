// Copyright (c) Thomas Parker, 2009.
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
// Translation of pcgen.cdom.facet.ClassLevelChangeFacet

import 'package:flutter_pcgen/src/cdom/enumeration/char_id.dart';
import 'package:flutter_pcgen/src/cdom/inst/pc_class_level.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/class_facet.dart';
import 'package:flutter_pcgen/src/cdom/facet/model/class_level_facet.dart';

/// Listens for PCClass level changes and updates [ClassLevelFacet] to reflect
/// the current set of active [PCClassLevel] objects.
class ClassLevelChangeFacet implements ClassLevelChangeListener {
  late ClassFacet classFacet;
  late ClassLevelFacet classLevelFacet;

  void init() {
    classFacet.addLevelChangeListener(this);
  }

  @override
  void levelChanged(ClassLevelChangeEvent lce) {
    _update(lce.getCharID(), lce.getPCClass() as PCClass,
        lce.getOldLevel(), lce.getNewLevel());
  }

  @override
  void levelObjectChanged(ClassLevelObjectChangeEvent lce) {
    final old = lce.getOldLevel() as PCClassLevel?;
    if (old == null) return;
    final id = lce.getCharID();
    final pcc = lce.getPCClass() as PCClass;
    if (classLevelFacet.remove(id, old, pcc)) {
      classLevelFacet.add(id, lce.getNewLevel() as PCClassLevel, pcc);
    }
  }

  void _update(CharID id, PCClass pcc, int oldLevel, int level) {
    for (int i = oldLevel + 1; i <= level; i++) {
      final classLevel = classFacet.getClassLevel(id, pcc, i);
      if (classLevel != null) classLevelFacet.add(id, classLevel, pcc);
    }
    for (int i = oldLevel; i > level; i--) {
      final classLevel = classFacet.getClassLevel(id, pcc, i);
      if (classLevel != null) classLevelFacet.remove(id, classLevel, pcc);
    }
  }
}

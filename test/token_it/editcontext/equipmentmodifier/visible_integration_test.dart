// Copyright (c) 2007 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of plugin.lsttokens.editcontext.equipmentmodifier.VisibleIntegrationTest

// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/VisibleIntegrationTest.java
// (3 own cases; token VISIBLE, on EquipmentModifier; Java VisibleToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: ObjectKey.VISIBILITY (YES default, NO hidden, QUALIFY), the last wins. The port keeps
  // the text in VISIBLE.
  const skips = <String, String>{};
  ownCases(ItKind.eqMod, 'VISIBLE', (o) => _obj<String>(o, 'VISIBLE'), skips: skips, [
    ('testRoundRobinSimple', ['QUALIFY'], ['NO'], 'NO'),
    ('testRoundRobinNoSet', null, ['QUALIFY'], 'QUALIFY'),
    ('testRoundRobinNoReset', ['YES'], [], 'YES'),
  ]);
}

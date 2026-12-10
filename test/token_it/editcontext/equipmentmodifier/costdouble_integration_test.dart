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
// Translation of plugin.lsttokens.editcontext.equipmentmodifier.CostdoubleIntegrationTest

// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/CostdoubleIntegrationTest.java
// (6 own cases; token COSTDOUBLE, on EquipmentModifier; Java CostdoubleToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: ObjectKey.COST_DOUBLE (YES true, NO false), the last wins. The port does not store it
  // (EXTRA_TOKENS_MAP, unread).
  const skips = <String, String>{
  };
  ownCases(ItKind.eqMod, 'COSTDOUBLE', (o) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<bool>('COST_DOUBLE')), skips: skips, [
    ('testRoundRobinSimple', ['NO'], ['YES'], true),
    ('testRoundRobinRemove', ['YES'], ['NO'], false),
    ('testRoundRobinNoSet', null, ['NO'], false),
    ('testRoundRobinNoReset', ['NO'], [], false),
    ('testRoundRobinYesSet', null, ['YES'], true),
    ('testRoundRobinYesReset', ['YES'], [], true),
  ]);
}

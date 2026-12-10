// Copyright (c) 2009 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of plugin.lsttokens.editcontext.UnencumberedMoveIntegrationTest

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/UnencumberedMoveIntegrationTest.java
// (own cases; token UNENCUMBEREDMOVE, on Ability; Java UnencumberedmoveLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// Read as the facade reads UNENCUMBERED_MOVE: the highest load and armor named.
List<int> _read(dynamic o) {
  var load = 0, armor = 0;
  for (final v in _list(o, 'UNENCUMBERED_MOVE')) {
    final u = v.toUpperCase();
    final i = const ['LIGHTLOAD', 'MEDIUMLOAD', 'HEAVYLOAD', 'OVERLOAD'].indexOf(u);
    if (i > load) load = i;
    if (u == 'MEDIUMARMOR' && armor < 1) armor = 1;
    if (u == 'HEAVYARMOR') armor = 2;
  }
  return [load, armor];
}

void main() {
  tearDownIt();
  // Java: each token puts both UNENCUMBERED_LOAD and UNENCUMBERED_ARMOR (LIGHT when not named): the
  // last token wins. Values as [load 0 light..3 overload, armor 0 light, 1 medium, 2 heavy].
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'UNENCUMBEREDMOVE', _read, skips: skips, [
    ('testRoundRobinSimple', ["MediumArmor"], ["HeavyArmor"], [0, 2]),
    ('testRoundRobinRemove', ["MediumArmor"], ["HeavyLoad|MediumArmor"], [2, 1]),
    ('testRoundRobinNoSet', null, ["HeavyLoad|MediumArmor"], [2, 1]),
    ('testRoundRobinNoReset', ["HeavyLoad|MediumArmor"], [], [2, 1]),
  ]);
}

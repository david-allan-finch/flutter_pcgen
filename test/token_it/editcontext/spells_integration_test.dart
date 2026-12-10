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
// Translation of plugin.lsttokens.editcontext.SpellsIntegrationTest

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/SpellsIntegrationTest.java
// (own cases; token SPELLS, on Ability; Java SpellsLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'INNATE_SPELLS');

void main() {
  tearDownIt();
  // Java: each SPELLS token adds its spells (book, times, level, DC); .CLEARALL removes them all.
  const skips = <String, String>{
  };
  ownCases(ItKind.feat, 'SPELLS', _read, skips: skips, [
    ('testRoundRobinSimple', ["SpellBook|TIMES=3|Fireball"], ["SpellBook|TIMES=1|Fireball|PRERACE:1,Human"], ["SpellBook|TIMES=3|Fireball", "SpellBook|TIMES=1|Fireball|PRERACE:1,Human"]),
    ('testRoundRobinNoSet', null, ["SpellBook|TIMES=1|Fireball,CL+5"], ["SpellBook|TIMES=1|Fireball,CL+5"]),
    ('testRoundRobinNoReset', ["SpellBook|TIMES=2|TIMEUNIT=Week|CASTERLEVEL=15|Fireball,CL+5|Lightning Bolt,25|!PRECLASS:1,Cleric=1|PRERACE:1,Human"], [], ["SpellBook|TIMES=2|TIMEUNIT=Week|CASTERLEVEL=15|Fireball,CL+5|Lightning Bolt,25|!PRECLASS:1,Cleric=1|PRERACE:1,Human"]),
    ('testRoundRobinClearSet', [".CLEARALL", "SpellBook|TIMES=3|Fireball"], null, ["SpellBook|TIMES=3|Fireball"]),
    ('testRoundRobinClearBase', [".CLEARALL"], ["SpellBook|TIMES=1|Fireball,CL+5"], ["SpellBook|TIMES=1|Fireball,CL+5"]),
    ('testRoundRobinClearMod', ["SpellBook|TIMES=1|Fireball,CL+5"], [".CLEARALL"], []),
    ('testRoundRobinClearBoth', [".CLEARALL"], [".CLEARALL"], []),
    ('testRoundRobinNoSetClear', null, [".CLEARALL"], []),
    ('testRoundRobinNoResetClear', [".CLEARALL"], [], []),
  ]);
}

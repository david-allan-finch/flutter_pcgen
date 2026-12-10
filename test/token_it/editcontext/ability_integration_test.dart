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
// Translation of plugin.lsttokens.editcontext.AbilityIntegrationTest

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/AbilityIntegrationTest.java
// (own cases; token ABILITY, on Ability; Java AbilityLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The port's entries as category|nature|item (prereqs left out).
List<String> _read(dynamic o) => [for (final e in _list(o, 'ABILITY_TOKEN_ENTRIES')) e.split('|').take(3).join('|')];

void main() {
  tearDownIt();
  // Java: one list per category and nature; .CLEAR (first) empties it, .CLEAR.x removes x.
  const skips = <String, String>{
  };
  ownCases(ItKind.feat, 'ABILITY', _read, skips: skips, [
    ('testRoundRobinSimple', ["FEAT|NORMAL|Abil1"], ["FEAT|VIRTUAL|TYPE=TestType"], ["FEAT|NORMAL|Abil1", "FEAT|VIRTUAL|TYPE=TestType"]),
    ('testRoundRobinRemove', ["FEAT|VIRTUAL|Abil1|Abil2"], ["FEAT|VIRTUAL|.CLEAR.Abil2"], ["FEAT|VIRTUAL|Abil1"]),
    ('testRoundRobinMixed', ["FEAT|VIRTUAL|.CLEAR.Abil2|Abil1"], ["FEAT|AUTOMATIC|.CLEAR.Abil1|Abil2"], ["FEAT|VIRTUAL|Abil1", "FEAT|AUTOMATIC|Abil2"]),
    ('testRoundRobinNoSet', null, ["FEAT|VIRTUAL|Abil1|Abil2"], ["FEAT|VIRTUAL|Abil1", "FEAT|VIRTUAL|Abil2"]),
    ('testRoundRobinNoReset', ["FEAT|VIRTUAL|Abil1|Abil2"], [], ["FEAT|VIRTUAL|Abil1", "FEAT|VIRTUAL|Abil2"]),
    ('testRoundRobinNoSetDotClear', null, ["FEAT|VIRTUAL|.CLEAR.Abil2"], []),
    ('testRoundRobinNoResetDotClear', ["FEAT|VIRTUAL|.CLEAR.Abil2"], [], []),
    ('testRoundRobinMixedClearDot', ["FEAT|VIRTUAL|.CLEAR"], ["FEAT|VIRTUAL|.CLEAR.Abil2"], []),
    ('testRoundRobinMixedDotClear', ["FEAT|VIRTUAL|.CLEAR.Abil2"], ["FEAT|VIRTUAL|.CLEAR"], []),
    ('testRoundRobinNoSetClear', null, ["FEAT|VIRTUAL|.CLEAR"], []),
    ('testRoundRobinNoResetClear', ["FEAT|VIRTUAL|.CLEAR"], [], []),
    ('testRoundRobinClearOrder', ["FEAT|VIRTUAL|.CLEAR", "FEAT|VIRTUAL|Abil1|Abil2"], ["FEAT|VIRTUAL|.CLEAR"], []),
  ]);
}

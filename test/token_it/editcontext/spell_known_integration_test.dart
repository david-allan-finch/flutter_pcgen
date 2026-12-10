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
// Translation of plugin.lsttokens.editcontext.SpellKnownIntegrationTest

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/SpellKnownIntegrationTest.java
// (own cases; token SPELLKNOWN, on Ability; Java SpellknownLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'SPELLKNOWN_CLASS');

void main() {
  tearDownIt();
  // Java: one (class list, level, spell) edge per spell, with the prereqs
  // (FP-166: kept after a tab, SpellLevelEntry).
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'SPELLKNOWN', _read, skips: skips, [
    ('testRoundRobinSimple', ["CLASS|Wizard=3|Bless"], ["CLASS|Cleric=2|Fireball|PRECLASS:1,Fighter=2"], ["Wizard|3|Bless", "Cleric|2|Fireball\tPRECLASS:1,Fighter=2"]),
    ('testRoundRobinNoSet', null, ["CLASS|SPELLCASTER.Arcane=2|Fireball|PRECLASS:1,Fighter=2"], ["SPELLCASTER.Arcane|2|Fireball\tPRECLASS:1,Fighter=2"]),
    ('testRoundRobinNoReset', ["CLASS|Wizard=2|Fireball,Lightning Bolt|PRECLASS:1,Fighter=2"], [], ["Wizard|2|Fireball\tPRECLASS:1,Fighter=2", "Wizard|2|Lightning Bolt\tPRECLASS:1,Fighter=2"]),
  ]);
}

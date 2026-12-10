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
// Translation of plugin.lsttokens.editcontext.NaturalAttacksIntegrationTest

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/NaturalAttacksIntegrationTest.java
// (own cases; token NATURALATTACKS, on Ability; Java NaturalattacksLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'NATURAL_ATTACKS');

void main() {
  tearDownIt();
  // Java: each attack becomes a natural weapon added to NATURAL_WEAPON (name, attacks, damage).
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'NATURALATTACKS', _read, skips: skips, [
    ('testRoundRobinSimple', ["Claw,Weapon.Natural.Melee.Piercing.Slashing,1,1d4"], ["Bite,Weapon.Natural.Melee.Piercing.Slashing,*2,1d4"], ["Claw:1:1d4", "Bite:2:1d4"]),
    ('testRoundRobinNoSet', null, ["Claw,Weapon.Natural.Melee.Piercing.Slashing,1,1d4"], ["Claw:1:1d4"]),
    ('testRoundRobinNoReset', ["Claw,Weapon.Natural.Melee.Piercing.Slashing,1,1d4"], [], ["Claw:1:1d4"]),
  ]);
}

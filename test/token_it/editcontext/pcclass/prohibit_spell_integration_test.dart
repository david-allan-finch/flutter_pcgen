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
// Translation of plugin.lsttokens.editcontext.pcclass.ProhibitSpellIntegrationTest

// FP-123 B2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/ProhibitSpellIntegrationTest.java
// (own cases; token PROHIBITSPELL, on PCClass; Java ProhibitspellToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'PROHIBIT_SPELLS');

void main() {
  tearDownIt();
  // Java: each token adds a SpellProhibitor (with its PREs) to ListKey.SPELL_PROHIBITOR.
  const skips = <String, String>{};
  ownCases(ItKind.pcClass, 'PROHIBITSPELL', _read, skips: skips, [
    ('testRoundRobinSimple', ["ALIGNMENT.Evil"], ["ALIGNMENT.Chaotic.Evil"], ["ALIGNMENT.Evil", "ALIGNMENT.Chaotic.Evil"]),
    ('testRoundRobinRemove', ["DESCRIPTOR.Fear"], ["SCHOOL.Illusion"], ["DESCRIPTOR.Fear", "SCHOOL.Illusion"]),
    ('testRoundRobinAdd', ["SPELL.Fireball,Lightning Bolt"], ["SUBSCHOOL.Healing"], ["SPELL.Fireball,Lightning Bolt", "SUBSCHOOL.Healing"]),
    ('testRoundRobinNoSet', null, ["DESCRIPTOR.Fear"], ["DESCRIPTOR.Fear"]),
    ('testRoundRobinNoReset', ["DESCRIPTOR.Fear"], [], ["DESCRIPTOR.Fear"]),
    ('testRoundRobinAddPrereq', ["SPELL.Fireball,Lightning Bolt"], ["SPELL.Fireball,Lightning Bolt|PRERACE:1,Human"], ["SPELL.Fireball,Lightning Bolt", "SPELL.Fireball,Lightning Bolt|PRERACE:1,Human"]),
    ('testRoundRobinRemovePrereq', ["SPELL.Fireball,Lightning Bolt|PRERACE:1,Human"], ["SPELL.Fireball,Lightning Bolt"], ["SPELL.Fireball,Lightning Bolt|PRERACE:1,Human", "SPELL.Fireball,Lightning Bolt"]),
  ]);
}

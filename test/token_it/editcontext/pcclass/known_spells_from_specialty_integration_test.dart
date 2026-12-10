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
// Translation of plugin.lsttokens.editcontext.pcclass.KnownSpellsFromSpecialtyIntegrationTest

// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/KnownSpellsFromSpecialtyIntegrationTest.java
// (AbstractIntegerIntegrationTestCase; token KNOWNSPELLSFROMSPECIALTY, on PCClass; Java KnownspellsfromspecialtyToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
int? _int(String? s) => s == null ? null : int.tryParse(s);

void main() {
  tearDownIt();
  // Java: IntegerKey.KNOWN_SPELLS_FROM_SPECIALTY, the last wins.
  const skips = <String, String>{};
  integerFamily(ItKind.pcClass, 'KNOWNSPELLSFROMSPECIALTY', (o) => (o as dynamic).getInt(IntegerKey.knownSpellsFromSpecialty) as int?, zero: false, negative: false, positive: true, overwrite: true, clear: false, skips: skips);
}

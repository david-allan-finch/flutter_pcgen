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
// Translation of plugin.lsttokens.editcontext.equipment.ContainsIntegrationTest

// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/ContainsIntegrationTest.java
// (AbstractIntegrationTestCase, 9 own; token CONTAINS, on Equipment; Java ContainsToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/map_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;
String? _str(dynamic o, StringKey k) => (o as dynamic).getString(k) as String?;

void main() {
  tearDownIt();
  // Java: each CONTAINS removes ListKey.CAPACITY and puts the totals: the last token wins.
  // The port keeps the last token text in CONTAINS_LIST (FP-143 part 4).
  const skips = <String, String>{}; // FP-143 part 4: all pass
  ownCases(ItKind.equipment, 'CONTAINS', (o) => _list(o, 'CONTAINS_LIST'), skips: skips, [
    ('testRoundRobinSimple', ['500'], ['UNLIM|Total=10|Paper=10|Scroll=10'], ['UNLIM|Total=10|Paper=10|Scroll=10']),
    ('testRoundRobinRemove', ['*15|Cookies=4|Crackers'], ['*15|Cookies=1|Crackers'], ['*15|Cookies=1|Crackers']),
    ('testRoundRobinAdd', ['50|Cookies'], ['50|Cookies=15|Crackers=25'], ['50|Cookies=15|Crackers=25']),
    ('testRoundRobinRemoveBase', ['15|Cookies=4|Crackers'], ['10|Cookies=4|Crackers'], ['10|Cookies=4|Crackers']),
    ('testRoundRobinAddBase', ['50|Cookies'], ['60|Cookies=15'], ['60|Cookies=15']),
    ('testRoundRobinNoSet', null, ['50%30|Any=25'], ['50%30|Any=25']),
    ('testRoundRobinNoReset', ['*15|Cookies=4|Crackers'], [], ['*15|Cookies=4|Crackers']),
    ('testRoundRobinSpecNoSet', null, ['5|Cookies=4|Crackers'], ['5|Cookies=4|Crackers']),
    ('testRoundRobinSpecNoReset', ['50%40'], [], ['50%40']),
  ]);
}

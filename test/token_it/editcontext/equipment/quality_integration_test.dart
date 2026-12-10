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
// Translation of plugin.lsttokens.editcontext.equipment.QualityIntegrationTest

// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/QualityIntegrationTest.java
// (AbstractIntegrationTestCase, 4 own; token QUALITY, on Equipment; Java QualityToken). Java's write-back half of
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
  // Java: MapKey.QUALITY, name to value; a repeated name replaces its value (FP-147).
  const skips = <String, String>{};
  ownCases(ItKind.equipment, 'QUALITY', (o) => (o as dynamic).getMapFor(MapKey.named<String, String>('QUALITY')), skips: skips, [
    ('testRoundRobinSimple', ['Quality Name|Quality Value'], ['Nieder\u00f6sterreich Quality|Nieder\u00f6sterreich'], {'Quality Name': 'Quality Value', 'Nieder\u00f6sterreich Quality': 'Nieder\u00f6sterreich'}),
    ('testRoundRobinRemove', ['Nieder\u00f6sterreich Quality|Nieder\u00f6sterreich'], ['Nieder\u00f6sterreich Quality|Nied'], {'Nieder\u00f6sterreich Quality': 'Nied'}),
    ('testRoundRobinNoSet', null, ['QualityName|QualityValue'], {'QualityName': 'QualityValue'}),
    ('testRoundRobinNoReset', ['QualityName|QualityValue'], [], {'QualityName': 'QualityValue'}),
  ]);
}

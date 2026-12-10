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
// Translation of plugin.lsttokens.editcontext.pcclass.MonNonSkillHDIntegrationTest

// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/MonNonSkillHDIntegrationTest.java
// (AbstractIntegerIntegrationTestCase; token MONNONSKILLHD, on PCClass; Java MonnonskillhdToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
int? _int(String? s) => s == null ? null : int.tryParse(s);

int? _sum(dynamic o, String category) {
  final bonuses = [
    for (final b in (o as dynamic).getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')) as List)
      if ((b as ParsedBonus).category == category) b
  ];
  return bonuses.isEmpty ? null : bonuses.fold<int>(0, (n, b) => n + int.parse(b.formula));
}

void main() {
  tearDownIt();
  // Java: each token adds a BONUS:MONNONSKILLHD|NUMBER|n (PRELEVELMAX:1) to ListKey.BONUS; they stack, so the
  // runtime result is the sum. The port adds a ParsedBonus to PARSED_BONUS (FP-143 part 4); read as the sum.
  const skips = <String, String>{}; // FP-143 part 4: all pass
  integerFamily(ItKind.pcClass, 'MONNONSKILLHD', (o) => _sum(o, 'MONNONSKILLHD'),
      zero: false, negative: false, positive: true, overwrite: false, clear: false, skips: skips,
      javaOverride: const {'testRoundRobinSimple': 3, 'testRoundRobinSimpleAppend': 3, 'testRoundRobinIdentical': 2});
}

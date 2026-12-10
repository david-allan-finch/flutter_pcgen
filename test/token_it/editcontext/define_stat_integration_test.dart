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
// Translation of plugin.lsttokens.editcontext.DefineStatIntegrationTest

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/DefineStatIntegrationTest.java
// (own cases; token DEFINESTAT, on Ability; Java DefineStatLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

Map<String, List<String>> _read(dynamic o) {
  final locks = <String>[], unlocks = <String>[];
  for (final t in _list(o, 'DEFINESTAT_LIST')) {
    final p = t.split('|');
    if (p.first.toUpperCase() == 'LOCK') locks.add('${p[1]}|${p[2]}');
    if (p.first.toUpperCase() == 'UNLOCK') unlocks.add(p[1]);
  }
  return {'LOCK': locks, 'UNLOCK': unlocks};
}

void main() {
  tearDownIt();
  // Java: LOCK adds a StatLock (stat, formula) to STAT_LOCKS, UNLOCK a stat to UNLOCKED_STATS, in order.
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'DEFINESTAT', _read, skips: skips, [
    ('testRoundRobinSimpleLock', ["LOCK|INT|15"], ["LOCK|STR|15"], {"LOCK": ["INT|15", "STR|15"], "UNLOCK": []}),
    ('testRoundRobinRemoveLock', ["LOCK|STR|4"], ["LOCK|STR|15"], {"LOCK": ["STR|4", "STR|15"], "UNLOCK": []}),
    ('testRoundRobinNoSetLock', null, ["LOCK|INT|21"], {"LOCK": ["INT|21"], "UNLOCK": []}),
    ('testRoundRobinNoResetLock', ["LOCK|INT|6"], [], {"LOCK": ["INT|6"], "UNLOCK": []}),
    ('testRoundRobinSimpleUnLock', ["UNLOCK|INT"], ["UNLOCK|STR"], {"LOCK": [], "UNLOCK": ["INT", "STR"]}),
    ('testRoundRobinRemoveUnLock', ["UNLOCK|STR"], ["UNLOCK|STR"], {"LOCK": [], "UNLOCK": ["STR", "STR"]}),
    ('testRoundRobinNoSetUnLock', null, ["UNLOCK|INT"], {"LOCK": [], "UNLOCK": ["INT"]}),
    ('testRoundRobinNoResetUnLock', ["UNLOCK|INT"], [], {"LOCK": [], "UNLOCK": ["INT"]}),
    ('testRoundRobinSimpleLockUnlock', ["LOCK|INT|15"], ["UNLOCK|STR"], {"LOCK": ["INT|15"], "UNLOCK": ["STR"]}),
    ('testRoundRobinAddRemoveLock', ["LOCK|STR|4"], ["UNLOCK|STR"], {"LOCK": ["STR|4"], "UNLOCK": ["STR"]}),
  ]);
}

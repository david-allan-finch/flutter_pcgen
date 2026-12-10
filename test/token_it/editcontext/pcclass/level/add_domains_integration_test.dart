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
// Translation of plugin.lsttokens.editcontext.pcclass.level.AddDomainsIntegrationTest

// FP-123 B3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/level/AddDomainsIntegrationTest.java
// (AbstractListIntegrationTestCase + 2 own; token ADDDOMAINS, on a class level; Java AdddomainsToken). Java's write-back
// half of each case is N/A here (the port does not write LST); each case
// checks the runtime result of the same lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/core/qualified_domain.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';

import '../../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
/// One entry per name, with the token's PREs (a trailing |PRExxx or a
/// name[PRExxx] bracket) kept as name|PRE, as Java's list holds them.
List<String> _split(String t) {
  final parts = t.split('|');
  final pres = [for (final x in parts) if (RegExp(r'^!?PRE[A-Z]+:').hasMatch(x)) x];
  return [
    for (final x in parts)
      if (!pres.contains(x))
        x.contains('[') ? '${x.substring(0, x.indexOf('['))}|${x.substring(x.indexOf('[') + 1, x.lastIndexOf(']'))}' : [x, ...pres].join('|'),
  ];
}

void main() {
  tearDownIt();
  // Java: each domain (with its PREs) added to the level's domain choice list.
  const skips = <String, String>{};
  List<String> read(dynamic o) => [
        // FP-146: the level-1 entries.
        for (final d in (o as dynamic).getSafeListFor(allowedDomainsKey) as List)
          if ((d as QualifiedDomain).level == 1) d.text,
      ];
  listFamily(ItKind.classLevel(1), 'ADDDOMAINS', read,
      typeLegal: false, allLegal: false, clearLegal: false, clearDotLegal: false, prereqLegal: false, skips: skips);
  // AddDomainsIntegrationTest's own cases.
  ownCases(ItKind.classLevel(1), 'ADDDOMAINS', read, skips: skips, [
    ('testRoundRobinAddBracketPrereq', ['TestWP1'], ['TestWP1[PRERACE:1,Human]'], ['TestWP1', 'TestWP1|PRERACE:1,Human']),
    ('testRoundRobinRemoveBracketPrereq', ['TestWP1[PRERACE:1,Human]'], ['TestWP1'], ['TestWP1|PRERACE:1,Human', 'TestWP1']),
  ]);
}

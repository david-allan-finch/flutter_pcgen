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
// Translation of plugin.lsttokens.editcontext.DescIntegrationTest

// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/DescIntegrationTest.java
// (AbstractTypeSafeListIntegrationTestCase; token DESC, on Ability). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/core/description.dart' as pd;
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

/// Java ListKey.DESCRIPTION: each DESC is one Description, written back as
/// its PCC text ("text|var"). The port keeps one description string.
// FP-143: ListKey.DESCRIPTION, each entry's PCC text (Java's unparse).
List<String> _read(dynamic o) => [
      for (final d in (o as dynamic).getSafeListFor(ListKey.getConstant<pd.Description>('DESCRIPTION')) as List)
        (d as pd.Description).getPCCText()
    ];

void main() {
  tearDownIt();
  // Java DescLst: "a|b" is one Description (text a, variable b); .CLEAR
  // empties the list; .CLEAR.x removes each entry its text matches (regex
  // find, ConsolidatedObjectCommitStrategy.removePatternFromList).
  typeSafeListFamily(ItKind.feat, 'DESC', _read,
      join: '|', clearLegal: true, clearDotLegal: true, skips: const {}, // FP-143: all pass
      javaOverride: const {
        'testRoundRobinDotClearJoinedOne': ['.CLEAR|TestWP2', 'TestWP1'],
        'testRoundRobinDotClearJoinedTwo': ['TestWP1', '.CLEAR|TestWP2'],
        'testRoundRobinDotClearDot': [],
        'testRoundRobinUselessDotClearDot': ['TestWP1|TestWP2'],
        'testRoundRobinDotClearDotAll': [],
      });
}

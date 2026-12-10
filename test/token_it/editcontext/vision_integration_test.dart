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
// Translation of plugin.lsttokens.editcontext.VisionIntegrationTest

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/VisionIntegrationTest.java
// (own cases; token VISION, on Ability; Java VisionLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'VISION_TYPES');

void main() {
  tearDownIt();
  // Java: each vision added to VISIONLIST; .CLEAR empties it, .CLEAR.x removes vision type x.
  const skips = <String, String>{
  };
  ownCases(ItKind.feat, 'VISION', _read, skips: skips, [
    ('testRoundRobinSimple', ["Normal (30')"], ["Darkvision (20')"], ["Normal (30')", "Darkvision (20')"]),
    ('testRoundRobinRemove', ["Darkvision (20')"], ["Darkvision (40')"], ["Darkvision (20')", "Darkvision (40')"]),
    ('testRoundRobinNoSet', null, ["Darkvision (20')"], ["Darkvision (20')"]),
    ('testRoundRobinNoReset', ["Darkvision (20')"], [], ["Darkvision (20')"]),
    ('testRoundRobinclearMod', ["Normal (30')"], [".CLEAR"], []),
    ('testRoundRobinClearBase', [".CLEAR"], ["Normal (30')"], ["Normal (30')"]),
    ('testRoundRobinClearBoth', [".CLEAR"], [".CLEAR"], []),
    ('testRoundRobinClearNoSet', null, [".CLEAR"], []),
    ('testRoundRobinClearNoReset', [".CLEAR"], [], []),
    // Java's runtime result: .CLEAR.Normal removes Vision(Normal, 0), and
    // Vision.equals also compares the distance, so Normal (30') stays
    // (Java's own test checks only the written LST).
    ('testRoundRobinClearDotMod', ["Normal (30')"], [".CLEAR.Normal"], ["Normal (30')"]),
    ('testRoundRobinClearDotBase', [".CLEAR.Normal"], ["Normal (30')"], ["Normal (30')"]),
    ('testRoundRobinClearDotBoth', [".CLEAR.Normal"], [".CLEAR.Normal"], []),
    ('testRoundRobinClearDotNoSet', null, [".CLEAR.Normal"], []),
    ('testRoundRobinClearDotNoReset', [".CLEAR.Normal"], [], []),
  ]);
}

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
    'testRoundRobinclearMod': 'VISION:.CLEAR kept as a vision, not a clear (VisionLst)',
    'testRoundRobinClearBase': 'VISION:.CLEAR kept as a vision, not a clear (VisionLst)',
    'testRoundRobinClearBoth': 'VISION:.CLEAR kept as a vision, not a clear (VisionLst)',
    'testRoundRobinClearNoSet': 'VISION:.CLEAR kept as a vision, not a clear (VisionLst)',
    'testRoundRobinClearNoReset': 'VISION:.CLEAR kept as a vision, not a clear (VisionLst)',
    'testRoundRobinClearDotMod': 'VISION:.CLEAR.x kept as a vision, not a removal of type x (VisionLst)',
    'testRoundRobinClearDotBase': 'VISION:.CLEAR.x kept as a vision, not a removal of type x (VisionLst)',
    'testRoundRobinClearDotBoth': 'VISION:.CLEAR.x kept as a vision, not a removal of type x (VisionLst)',
    'testRoundRobinClearDotNoSet': 'VISION:.CLEAR.x kept as a vision, not a removal of type x (VisionLst)',
    'testRoundRobinClearDotNoReset': 'VISION:.CLEAR.x kept as a vision, not a removal of type x (VisionLst)',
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
    ('testRoundRobinClearDotMod', ["Normal (30')"], [".CLEAR.Normal"], []),
    ('testRoundRobinClearDotBase', [".CLEAR.Normal"], ["Normal (30')"], ["Normal (30')"]),
    ('testRoundRobinClearDotBoth', [".CLEAR.Normal"], [".CLEAR.Normal"], []),
    ('testRoundRobinClearDotNoSet', null, [".CLEAR.Normal"], []),
    ('testRoundRobinClearDotNoReset', [".CLEAR.Normal"], [], []),
  ]);
}

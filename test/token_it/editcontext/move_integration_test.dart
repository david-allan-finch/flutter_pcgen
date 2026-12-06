// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/MoveIntegrationTest.java
// (own cases; token MOVE, on Ability; Java MoveLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'MOVE_SPEEDS');

void main() {
  tearDownIt();
  // Java: each MOVE adds a SimpleMovement (type, speed) to SIMPLEMOVEMENT.
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'MOVE', _read, skips: skips, [
    ('testRoundRobinSimple', ["Normal,30"], ["Fly,20"], ["Normal:30", "Fly:20"]),
    ('testRoundRobinRemove', ["Fly,20"], ["Fly,35"], ["Fly:20", "Fly:35"]),
    ('testRoundRobinNoSet', null, ["Fly,20"], ["Fly:20"]),
    ('testRoundRobinNoReset', ["Fly,20"], [], ["Fly:20"]),
  ]);
}

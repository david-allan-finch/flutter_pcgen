// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/PreIntegrationTest.java
// (own cases; token PRE, on Ability; Java PreLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

int _read(dynamic o) => ((o as dynamic).getPrerequisiteList() as List).length;

void main() {
  tearDownIt();
  // Java: PRE:.CLEAR clears the prerequisite list; nothing is added.
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'PRE', _read, skips: skips, [
    ('testRoundRobinSimple', [".CLEAR"], [".CLEAR"], 0),
    ('testRoundRobinNoSet', null, [".CLEAR"], 0),
    ('testRoundRobinNoReset', [".CLEAR"], [], 0),
  ]);
}

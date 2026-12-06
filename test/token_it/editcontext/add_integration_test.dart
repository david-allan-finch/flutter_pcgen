// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/AddIntegrationTest.java
// (own cases; token ADD, on Ability; Java AddLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => [
  for (final k in const ['ADD_CLASS_SKILLS', 'ADD_FEATS', 'ADD_ABILITIES', 'LANG_BONUS', 'SPELLCASTER_TYPE', 'CHOICE_BONUS_TEXT'])
    ..._list(o, k),
];

void main() {
  tearDownIt();
  // Java: ADD:.CLEAR removes ListKey.ADD; .CLEAR.LEVELn (outside a class level) is refused. Nothing is added.
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'ADD', _read, skips: skips, [
    ('testRoundRobinSimple', [".CLEAR"], [".CLEAR"], []),
    ('testRoundRobinNoSet', null, [".CLEAR"], []),
    ('testRoundRobinNoReset', [".CLEAR"], [], []),
    ('testRoundRobinLevelSimple', [".CLEAR.LEVEL1"], [".CLEAR.LEVEL1"], []),
    ('testRoundRobinLevelNoSet', null, [".CLEAR.LEVEL1"], []),
    ('testRoundRobinLevelNoReset', [".CLEAR.LEVEL1"], [], []),
  ]);
}

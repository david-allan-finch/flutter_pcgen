// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/QualifyIntegrationTest.java
// (own cases; token QUALIFY, on Ability; Java QualifyToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'QUALIFY_LIST');

void main() {
  tearDownIt();
  // Java: one Qualifier per reference, added to ListKey.QUALIFY.
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'QUALIFY', _read, skips: skips, [
    ('testRoundRobinSimple', ["ABILITY=FEAT|My Feat"], ["SPELL|Lightning Bolt"], ["ABILITY=FEAT|My Feat", "SPELL|Lightning Bolt"]),
    ('testRoundRobinRemove', ["SPELL|Lightning Bolt"], ["SPELL|Fireball"], ["SPELL|Lightning Bolt", "SPELL|Fireball"]),
    ('testRoundRobinNoSet', null, ["ABILITY=NEWCAT|Abil3"], ["ABILITY=NEWCAT|Abil3"]),
    ('testRoundRobinNoReset', ["ABILITY=NEWCAT|Abil3"], [], ["ABILITY=NEWCAT|Abil3"]),
  ]);
}

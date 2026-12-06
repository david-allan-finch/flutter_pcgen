// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/UDamIntegrationTest.java
// (own cases; token UDAM, on Ability; Java UdamLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

String? _read(dynamic o) => (o as dynamic).getString(StringKey.damage) as String?;

void main() {
  tearDownIt();
  // Java: UDAM redefines UNARMED_DAMAGE (a second one replaces the first); .CLEAR removes it.
  const skips = <String, String>{
    'testRoundRobinClearMod': 'UDAM:.CLEAR kept as a value, not a removal (UdamLst)',
    'testRoundRobinClearBoth': 'UDAM:.CLEAR kept as a value, not a removal (UdamLst)',
    'testRoundRobinClearNoSet': 'UDAM:.CLEAR kept as a value, not a removal (UdamLst)',
    'testRoundRobinClearNoReset': 'UDAM:.CLEAR kept as a value, not a removal (UdamLst)',
  };
  ownCases(ItKind.feat, 'UDAM', _read, skips: skips, [
    ('testRoundRobinSimple', ["1,2,3,4,5,6,7,8,9"], ["1,2,3,4*form,5*form,6,7*form,8,9"], "1,2,3,4*form,5*form,6,7*form,8,9"),
    ('testRoundRobinNoSet', null, ["1,2,3,4,5,6,7,8,9"], "1,2,3,4,5,6,7,8,9"),
    ('testRoundRobinNoReset', ["1,2,3,4,5,6,7,8,9"], [], "1,2,3,4,5,6,7,8,9"),
    ('testRoundRobinClearBase', [".CLEAR"], ["1,2,3,4*form,5*form,6,7*form,8,9"], "1,2,3,4*form,5*form,6,7*form,8,9"),
    ('testRoundRobinClearMod', ["1,2,3,4,5,6,7,8,9"], [".CLEAR"], null),
    ('testRoundRobinClearBoth', [".CLEAR"], [".CLEAR"], null),
    ('testRoundRobinClearNoSet', null, [".CLEAR"], null),
    ('testRoundRobinClearNoReset', [".CLEAR"], [], null),
  ]);
}

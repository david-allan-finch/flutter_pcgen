// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/DrIntegrationTest.java
// (own cases; token DR, on Ability; Java DrLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'DR_LIST');

void main() {
  tearDownIt();
  // Java: each DR added to ListKey.DAMAGE_REDUCTION; .CLEAR removes the list.
  const skips = <String, String>{
    'testRoundRobinClearBase': 'DR:.CLEAR stored as a DR by the loader (the facade clears it since FP-80; DrLst removes the list at load)',
    'testRoundRobinClearMod': 'DR:.CLEAR stored as a DR by the loader (the facade clears it since FP-80; DrLst removes the list at load)',
    'testRoundRobinClearBoth': 'DR:.CLEAR stored as a DR by the loader (the facade clears it since FP-80; DrLst removes the list at load)',
    'testRoundRobinNoSetClear': 'DR:.CLEAR stored as a DR by the loader (the facade clears it since FP-80; DrLst removes the list at load)',
    'testRoundRobinNoResetClear': 'DR:.CLEAR stored as a DR by the loader (the facade clears it since FP-80; DrLst removes the list at load)',
  };
  ownCases(ItKind.feat, 'DR', _read, skips: skips, [
    ('testRoundRobinSimple', ["10/+1 and Silver"], ["10/+1"], ["10/+1 and Silver", "10/+1"]),
    ('testRoundRobinRemove', ["10/+1"], ["10/+1 and Silver"], ["10/+1", "10/+1 and Silver"]),
    ('testRoundRobinNoSet', null, ["10/+1 and Silver"], ["10/+1 and Silver"]),
    ('testRoundRobinNoReset', ["10/+1"], [], ["10/+1"]),
    ('testRoundRobinClearBase', [".CLEAR"], ["10/+1"], ["10/+1"]),
    ('testRoundRobinClearMod', ["10/+1 and Silver"], [".CLEAR"], []),
    ('testRoundRobinClearBoth', [".CLEAR"], [".CLEAR"], []),
    ('testRoundRobinNoSetClear', null, [".CLEAR"], []),
    ('testRoundRobinNoResetClear', [".CLEAR"], [], []),
  ]);
}

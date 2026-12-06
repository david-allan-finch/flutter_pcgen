// FP-123 C1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/AltTypeIntegrationTest.java
// (AbstractTypeSafeListIntegrationTestCase + 3 own; token ALTTYPE, on Equipment; Java AlttypeToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;
List<String> _read(dynamic o) => _list(o, 'ALT_TYPE_LIST');

void main() {
  tearDownIt();
  // Java: the alternate head's ListKey.TYPE: each type added (a repeat too); .CLEAR empties it;
  // REMOVE.x removes x; ADD. adds.
  const skips = <String, String>{
    'testRoundRobinClear': 'ALTTYPE:.CLEAR kept as a type CLEAR, not an emptied list (AlttypeToken)',
    'testRoundRobinDotClearJoinedOne': 'ALTTYPE:.CLEAR kept as a type CLEAR, not an emptied list (AlttypeToken)',
    'testRoundRobinDotClearJoinedTwo': 'ALTTYPE:.CLEAR kept as a type CLEAR, not an emptied list (AlttypeToken)',
    'testRoundRobinDotClearSecond': 'ALTTYPE:.CLEAR kept as a type CLEAR, not an emptied list (AlttypeToken)',
    'testRoundRobinDotClearFirst': 'ALTTYPE:.CLEAR kept as a type CLEAR, not an emptied list (AlttypeToken)',
    'testRoundRobinDoubleDotClear': 'ALTTYPE:.CLEAR kept as a type CLEAR, not an emptied list (AlttypeToken)',
    'testRoundRobinUselessDotClear': 'ALTTYPE:.CLEAR kept as a type CLEAR, not an emptied list (AlttypeToken)',
    'testRoundRobinRemove': 'ALTTYPE REMOVE.x kept as types, not a removal (AlttypeToken)',
    'testRoundRobinAddRemove': 'ALTTYPE REMOVE.x kept as types, not a removal (AlttypeToken)',
    'testRoundRobinInsert': 'ALTTYPE REMOVE.x kept as types, not a removal (AlttypeToken)',
  };
  typeSafeListFamily(ItKind.equipment, 'ALTTYPE', _read, join: '.', clearLegal: true, clearDotLegal: false, skips: skips);
  // AltTypeIntegrationTest's own cases.
  ownCases(ItKind.equipment, 'ALTTYPE', _read, skips: skips, [
    ('testRoundRobinRemove', null, ['REMOVE.TestWP2'], <String>[]),
    ('testRoundRobinAddRemove', ['TestWP2'], ['REMOVE.TestWP2'], <String>[]),
    ('testRoundRobinInsert', ['TestWP2'], ['TestWP1.REMOVE.TestWP2'], ['TestWP1']),
  ]);
}

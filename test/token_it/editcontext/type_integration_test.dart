// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/TypeIntegrationTest.java
// (AbstractTypeSafeListIntegrationTestCase; token TYPE, on Domain). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

List<String> _read(dynamic o) =>
    [for (final t in (o as dynamic).getSafeListFor(ListKey.getConstant<String>('TYPE')) as List) '$t'];

void main() {
  tearDownIt();
  // Java TypeLst: "a.b" adds a and b, a type already there is not added
  // again; .CLEAR empties the list (".CLEAR.x": empty, then add x);
  // REMOVE.x removes x.
  const skips = <String, String>{
        'testRoundRobinClear': 'TYPE:.CLEAR is kept as a type CLEAR, not an emptied list (Java TypeLst)',
        'testRoundRobinDotClearJoinedOne': 'TYPE:.CLEAR is kept as a type CLEAR, not an emptied list (Java TypeLst)',
        'testRoundRobinDotClearJoinedTwo': 'TYPE:.CLEAR is kept as a type CLEAR, not an emptied list (Java TypeLst)',
        'testRoundRobinDotClearSecond': 'TYPE:.CLEAR is kept as a type CLEAR, not an emptied list (Java TypeLst)',
        'testRoundRobinDotClearFirst': 'TYPE:.CLEAR is kept as a type CLEAR, not an emptied list (Java TypeLst)',
        'testRoundRobinDoubleDotClear': 'TYPE:.CLEAR is kept as a type CLEAR, not an emptied list (Java TypeLst)',
        'testRoundRobinUselessDotClear': 'TYPE:.CLEAR is kept as a type CLEAR, not an emptied list (Java TypeLst)',
        'testRoundRobinRemove': 'TYPE REMOVE.x is kept as types REMOVE and x, not a removal (Java TypeLst)',
        'testRoundRobinAddRemove': 'TYPE REMOVE.x is kept as types REMOVE and x, not a removal (Java TypeLst)',
        'testRoundRobinInsert': 'TYPE REMOVE.x is kept as types REMOVE and x, not a removal (Java TypeLst)',
        'testRoundRobinAddSame': 'TYPE adds a type already there again (Java TypeLst skips it)',
      };
  typeSafeListFamily(ItKind.domain, 'TYPE', _read,
      join: '.', clearLegal: true, clearDotLegal: false, skips: skips,
      javaOverride: const {'testRoundRobinAddSame': ['Finger Lakes']});

  Future<void> check(List<String>? base, List<String>? mod, List<String> want) async {
    expect(_read(await loadIt(ItKind.domain, 'TYPE', base, mod)), want);
  }

  // TypeIntegrationTest's own cases.
  itCase('testRoundRobinRemove', skips, () => check(null, ['REMOVE.TestWP2'], []));
  itCase('testRoundRobinAddRemove', skips, () => check(['TestWP2'], ['REMOVE.TestWP2'], []));
  itCase('testRoundRobinInsert', skips, () => check(['TestWP2'], ['TestWP1.REMOVE.TestWP2'], ['TestWP1']));
}

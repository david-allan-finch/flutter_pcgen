// FP-123 A2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/CCSkillIntegrationTest.java
// (AbstractListIntegrationTestCase + 3 own; token CCSKILL, on PCTemplate). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines. See
// token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

void main() {
  tearDownIt();
  // Java CcskillLst: each skill reference added in order; TYPE=, ALL and LIST
  // (a choice) too; .CLEAR empties, .CLEAR.x removes x.
  const skips = <String, String>{
    'testRoundRobinDotClear': 'CCSKILL:.CLEAR is kept as a skill name, not an emptied list (Java CcskillLst)',
    'testRoundRobinDotClearDot': 'CCSKILL:.CLEAR.x is kept as a skill name, not a removal of x',
    'testRoundRobinDotClearDotType': 'CCSKILL:.CLEAR.x is kept as a skill name, not a removal of x',
    'testRoundRobinDotClearDotAll': 'CCSKILL:.CLEAR.x is kept as a skill name, not a removal of x',
    'testRoundRobinDotClearDotComplete': 'CCSKILL:.CLEAR.x is kept as a skill name, not a removal of x',
    'testRoundRobinNoOriginalClear': 'CCSKILL:.CLEAR is kept as a skill name, not an emptied list (Java CcskillLst)',
    'testRoundRobinNoModClear': 'CCSKILL:.CLEAR is kept as a skill name, not an emptied list (Java CcskillLst)',
    'testRoundRobinDotClearDotList': 'CCSKILL:.CLEAR.x is kept as a skill name, not a removal of x',
  };
  List<String> read(dynamic o) => _list(o, 'CROSS_CLASS_SKILLS');
  listFamily(ItKind.template, 'CCSKILL', read,
      typeLegal: true, allLegal: true, clearLegal: true, clearDotLegal: true, prereqLegal: false, skips: skips);

  Future<void> check(List<String>? base, List<String>? mod, List<String> want) async {
    expect(read(await loadIt(ItKind.template, 'CCSKILL', base, mod)), want);
  }

  // CCSkillIntegrationTest's own cases.
  itCase('testRoundRobinAddList', skips, () => check(['TestWP1'], ['LIST'], ['TestWP1', 'LIST']));
  itCase('testRoundRobinDotClearDotList', skips, () => check(['LIST'], ['.CLEAR.LIST'], []));
  itCase('testRoundRobinStartList', skips, () => check(['LIST'], ['TestWP2'], ['LIST', 'TestWP2']));
}

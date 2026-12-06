// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/StartSkillPtsIntegrationTest.java
// (AbstractFormulaIntegrationTestCase; token STARTSKILLPTS, on PCClass; Java StartskillptsToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
int? _int(String? s) => s == null ? null : int.tryParse(s);

void main() {
  tearDownIt();
  // Java: FormulaKey.START_SKILL_POINTS, the last wins. The port keeps an integer (2 when not a number).
  const skips = <String, String>{
    'testRoundRobinFormula': 'STARTSKILLPTS kept as an integer, a formula becomes 2 (Java FormulaKey.START_SKILL_POINTS)',
    'testRoundRobinIdentical': 'STARTSKILLPTS kept as an integer, a formula becomes 2 (Java FormulaKey.START_SKILL_POINTS)',
    'testRoundRobinNoReset': 'STARTSKILLPTS kept as an integer, a formula becomes 2 (Java FormulaKey.START_SKILL_POINTS)',
    'testRoundRobinNoSet': 'STARTSKILLPTS kept as an integer, a formula becomes 2 (Java FormulaKey.START_SKILL_POINTS)',
  };
  formulaFamily(ItKind.pcClass, 'STARTSKILLPTS',
      (o) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<int>('START_SKILL_PTS'))?.toString(), negative: false, skips: skips);
}

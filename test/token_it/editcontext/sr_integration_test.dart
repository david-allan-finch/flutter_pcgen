// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/SrIntegrationTest.java
// (AbstractFormulaIntegrationTestCase; token SR, on Equipment). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

String? _read(dynamic o) =>
    (o as dynamic).getObject(CDOMObjectKey.getConstant<String>('SR_FORMULA')) as String?;

void main() {
  tearDownIt();
  // Java SrLst: ObjectKey.SR (a formula), the last wins; .CLEAR removes it.
  formulaFamily(ItKind.equipment, 'SR', _read, negative: false, skips: const {});

  const skips = <String, String>{
        'testRoundRobinClearMod': 'SR:.CLEAR is kept as the formula, not removed (Java SrLst)',
        'testRoundRobinIdenticalClear': 'SR:.CLEAR is kept as the formula, not removed (Java SrLst)',
        'testRoundRobinNoSetClear': 'SR:.CLEAR is kept as the formula, not removed (Java SrLst)',
        'testRoundRobinNoResetClear': 'SR:.CLEAR is kept as the formula, not removed (Java SrLst)',
      };
  Future<void> check(List<String>? base, List<String>? mod, String? want) async {
    expect(_read(await loadIt(ItKind.equipment, 'SR', base, mod)), want);
  }

  // SrIntegrationTest's own cases.
  itCase('testRoundRobinSimpleClear', skips, () => check(['.CLEAR'], ['2'], '2'));
  itCase('testRoundRobinClearMod', skips, () => check(['1'], ['.CLEAR'], null));
  itCase('testRoundRobinIdenticalClear', skips, () => check(['.CLEAR'], ['.CLEAR'], null));
  itCase('testRoundRobinNoSetClear', skips, () => check(null, ['.CLEAR'], null));
  itCase('testRoundRobinNoResetClear', skips, () => check(['.CLEAR'], [], null));
}

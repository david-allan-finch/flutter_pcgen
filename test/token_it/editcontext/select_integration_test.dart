// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/SelectIntegrationTest.java
// (AbstractFormulaIntegrationTestCase; token SELECT, on Equipment). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/formula_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

void main() {
  tearDownIt();
  // Java SelectLst: FormulaKey.SELECT, the last wins.
  formulaFamily(ItKind.equipment, 'SELECT', (o) => (o as dynamic).getFormula(FormulaKey.select) as String?,
      negative: false, skips: const {
      });
}

// FP-123 C1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/CostpreIntegrationTest.java
// (AbstractFormulaIntegrationTestCase; token COSTPRE, on EquipmentModifier; Java CostpreToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/formula_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: FormulaKey.BASECOST, the last wins. The port does not store it (EXTRA_TOKENS_MAP, unread).
  const skips = <String, String>{
  };
  formulaFamily(ItKind.eqMod, 'COSTPRE', (o) => (o as dynamic).getFormula(FormulaKey.basecost) as String?, negative: false, skips: skips);
}

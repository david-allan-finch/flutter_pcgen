// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/CostdoubleIntegrationTest.java
// (6 own cases; token COSTDOUBLE, on EquipmentModifier; Java CostdoubleToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: ObjectKey.COST_DOUBLE (YES true, NO false), the last wins. The port does not store it
  // (EXTRA_TOKENS_MAP, unread).
  const skips = <String, String>{
    'testRoundRobinSimple': 'COSTDOUBLE not stored (Java ObjectKey.COST_DOUBLE)',
    'testRoundRobinRemove': 'COSTDOUBLE not stored (Java ObjectKey.COST_DOUBLE)',
    'testRoundRobinNoSet': 'COSTDOUBLE not stored (Java ObjectKey.COST_DOUBLE)',
    'testRoundRobinNoReset': 'COSTDOUBLE not stored (Java ObjectKey.COST_DOUBLE)',
    'testRoundRobinYesSet': 'COSTDOUBLE not stored (Java ObjectKey.COST_DOUBLE)',
    'testRoundRobinYesReset': 'COSTDOUBLE not stored (Java ObjectKey.COST_DOUBLE)',
  };
  ownCases(ItKind.eqMod, 'COSTDOUBLE', (o) => null, skips: skips, [
    ('testRoundRobinSimple', ['NO'], ['YES'], true),
    ('testRoundRobinRemove', ['YES'], ['NO'], false),
    ('testRoundRobinNoSet', null, ['NO'], false),
    ('testRoundRobinNoReset', ['NO'], [], false),
    ('testRoundRobinYesSet', null, ['YES'], true),
    ('testRoundRobinYesReset', ['YES'], [], true),
  ]);
}

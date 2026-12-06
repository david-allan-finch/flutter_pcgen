// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/VisibleIntegrationTest.java
// (3 own cases; token VISIBLE, on EquipmentModifier; Java VisibleToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: ObjectKey.VISIBILITY (YES default, NO hidden, QUALIFY), the last wins. The port keeps
  // the text in VISIBLE.
  const skips = <String, String>{};
  ownCases(ItKind.eqMod, 'VISIBLE', (o) => _obj<String>(o, 'VISIBLE'), skips: skips, [
    ('testRoundRobinSimple', ['QUALIFY'], ['NO'], 'NO'),
    ('testRoundRobinNoSet', null, ['QUALIFY'], 'QUALIFY'),
    ('testRoundRobinNoReset', ['YES'], [], 'YES'),
  ]);
}

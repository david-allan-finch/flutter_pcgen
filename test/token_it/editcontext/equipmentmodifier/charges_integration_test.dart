// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/ChargesIntegrationTest.java
// (5 own cases; token CHARGES, on EquipmentModifier; Java ChargesToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: IntegerKey.MIN_CHARGES and MAX_CHARGES (min|max), the last wins. Read as min|max;
  // the port keeps both since FP-143 part 4.
  const skips = <String, String>{}; // FP-143 part 4: all pass
  ownCases(ItKind.eqMod, 'CHARGES', (o) => '${(o as dynamic).getInt(IntegerKey.minCharges)}|${(o as dynamic).getInt(IntegerKey.maxCharges)}', skips: skips, [
    ('testRoundRobinSimple', ['1|2'], ['4|5'], '4|5'),
    ('testRoundRobinRemove', ['7|16'], ['7|9'], '7|9'),
    ('testRoundRobinAdd', ['7|16'], ['9|16'], '9|16'),
    ('testRoundRobinNoSet', null, ['3|6'], '3|6'),
    ('testRoundRobinNoReset', ['4|89'], [], '4|89'),
  ]);
}

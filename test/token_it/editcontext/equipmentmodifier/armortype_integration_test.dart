// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/ArmortypeIntegrationTest.java
// (4 own cases; token ARMORTYPE, on EquipmentModifier; Java ArmortypeToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: each ARMORTYPE adds a ChangeArmorType (old|new) to ListKey.ARMORTYPE. Types match
  // without case, so entries are in upper case. The port's list is ARMORTYPE_CHANGES (FP-143 part 4).
  const skips = <String, String>{}; // FP-143 part 4: all pass
  ownCases(ItKind.eqMod, 'ARMORTYPE', (o) => [for (final v in _list(o, 'ARMORTYPE_CHANGES')) v.toUpperCase()], skips: skips, [
    ('testRoundRobinSimple', ['Light|Medium'], ['Light|Heavy'], ['LIGHT|MEDIUM', 'LIGHT|HEAVY']),
    ('testRoundRobinRemove', ['Light|Medium'], ['Heavy|Medium'], ['LIGHT|MEDIUM', 'HEAVY|MEDIUM']),
    ('testRoundRobinNoSet', null, ['Light|Medium'], ['LIGHT|MEDIUM']),
    ('testRoundRobinNoReset', ['Light|Heavy'], [], ['LIGHT|HEAVY']),
  ]);
}

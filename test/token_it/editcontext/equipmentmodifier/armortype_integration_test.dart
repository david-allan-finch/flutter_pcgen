// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/ArmortypeIntegrationTest.java
// (4 own cases; token ARMORTYPE, on EquipmentModifier; Java ArmortypeToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: each ARMORTYPE adds a ChangeArmorType (old|new) to ListKey.ARMORTYPE. Types match
  // without case, so entries are in upper case. The port keeps one text in ARMOR_TYPE.
  const skips = <String, String>{
    'testRoundRobinSimple': 'ARMORTYPE keeps one text; Java adds each to ListKey.ARMORTYPE',
    'testRoundRobinRemove': 'ARMORTYPE keeps one text; Java adds each to ListKey.ARMORTYPE',
  };
  ownCases(ItKind.eqMod, 'ARMORTYPE', (o) => [if (_obj<dynamic>(o, 'ARMOR_TYPE') case final v?) '$v'.toUpperCase()], skips: skips, [
    ('testRoundRobinSimple', ['Light|Medium'], ['Light|Heavy'], ['LIGHT|MEDIUM', 'LIGHT|HEAVY']),
    ('testRoundRobinRemove', ['Light|Medium'], ['Heavy|Medium'], ['LIGHT|MEDIUM', 'HEAVY|MEDIUM']),
    ('testRoundRobinNoSet', null, ['Light|Medium'], ['LIGHT|MEDIUM']),
    ('testRoundRobinNoReset', ['Light|Heavy'], [], ['LIGHT|HEAVY']),
  ]);
}

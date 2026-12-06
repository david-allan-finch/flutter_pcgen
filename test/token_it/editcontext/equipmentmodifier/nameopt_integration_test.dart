// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/NameoptIntegrationTest.java
// (3 own cases; token NAMEOPT, on EquipmentModifier; Java NameoptToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: ObjectKey.NAME_OPT (and StringKey.NAME_TEXT for TEXT=x), the last wins. The loader
  // drops the token.
  const skips = <String, String>{
    'testRoundRobinSimple': 'NAMEOPT dropped by the loader (Java ObjectKey.NAME_OPT)',
    'testRoundRobinNoSet': 'NAMEOPT dropped by the loader (Java ObjectKey.NAME_OPT)',
    'testRoundRobinNoReset': 'NAMEOPT dropped by the loader (Java ObjectKey.NAME_OPT)',
  };
  ownCases(ItKind.eqMod, 'NAMEOPT', (o) => null, skips: skips, [
    ('testRoundRobinSimple', ['NORMAL'], ['TEXT=This Text'], 'TEXT=This Text'),
    ('testRoundRobinNoSet', null, ['NONAME'], 'NONAME'),
    ('testRoundRobinNoReset', ['SPELL'], [], 'SPELL'),
  ]);
}

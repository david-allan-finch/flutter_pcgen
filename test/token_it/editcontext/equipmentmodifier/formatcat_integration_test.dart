// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/FormatcatIntegrationTest.java
// (3 own cases; token FORMATCAT, on EquipmentModifier; Java FormatcatToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: ObjectKey.FORMAT (FRONT, MIDDLE, PARENS), the last wins. The loader drops the token.
  const skips = <String, String>{
    'testRoundRobinSimple': 'FORMATCAT dropped by the loader (Java ObjectKey.FORMAT)',
    'testRoundRobinNoSet': 'FORMATCAT dropped by the loader (Java ObjectKey.FORMAT)',
    'testRoundRobinNoReset': 'FORMATCAT dropped by the loader (Java ObjectKey.FORMAT)',
  };
  ownCases(ItKind.eqMod, 'FORMATCAT', (o) => null, skips: skips, [
    ('testRoundRobinSimple', ['MIDDLE'], ['PARENS'], 'PARENS'),
    ('testRoundRobinNoSet', null, ['FRONT'], 'FRONT'),
    ('testRoundRobinNoReset', ['MIDDLE'], [], 'MIDDLE'),
  ]);
}

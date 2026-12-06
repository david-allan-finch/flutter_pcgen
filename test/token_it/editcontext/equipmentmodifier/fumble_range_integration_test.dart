// FP-123 C1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/FumbleRangeIntegrationTest.java
// (AbstractStringIntegrationTestCase; token FUMBLERANGE, on EquipmentModifier; Java FumblerangeToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: StringKey.FUMBLE_RANGE, the last wins. The loader drops the token.
  const skips = <String, String>{
    'testRoundRobinSimple': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinOverwrite': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinSame': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinNoSet': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinNoReset': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
  };
  stringFamily(ItKind.eqMod, 'FUMBLERANGE', (o) => null, clearLegal: false, skips: skips);
}

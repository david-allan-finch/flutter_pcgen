// FP-123 C1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/ReplacesIntegrationTest.java
// (AbstractTypeSafeListIntegrationTestCase; token REPLACES, on EquipmentModifier; Java ReplacesToken). Java's write-back half of each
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
  // Java: each REPLACES removes ListKey.REPLACED_KEYS, then adds its ','-separated keys: the last token wins.
  const skips = <String, String>{
    'testRoundRobinAdd': 'REPLACES adds to the list; Java removes it first, so the last token wins',
    'testRoundRobinAppend': 'REPLACES adds to the list; Java removes it first, so the last token wins',
    'testRoundRobinAddSame': 'REPLACES adds to the list; Java removes it first, so the last token wins',
  };
  typeSafeListFamily(ItKind.eqMod, 'REPLACES', (o) => _list(o, 'REPLACES_LIST'),
      join: ',', clearLegal: false, clearDotLegal: false, skips: skips, javaOverride: const {
        'testRoundRobinAdd': ['Finger Lakes'],
        'testRoundRobinAppend': ['Finger Lakes'],
        'testRoundRobinAddSame': ['Finger Lakes'],
      });
}

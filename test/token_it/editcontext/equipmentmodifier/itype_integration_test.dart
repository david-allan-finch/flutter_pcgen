// FP-123 C1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/ItypeIntegrationTest.java
// (AbstractTypeSafeListIntegrationTestCase; token ITYPE, on EquipmentModifier; Java ItypeToken). Java's write-back half of each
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
  // Java: each ITYPE removes ListKey.ITEM_TYPES, then adds its '.'-separated types: the last token wins.
  // Types match without case (Type.getConstant), so both sides are read in upper case.
  const skips = <String, String>{
    'testRoundRobinAdd': 'ITYPE adds to the list; Java removes it first, so the last token wins',
    'testRoundRobinAppend': 'ITYPE adds to the list; Java removes it first, so the last token wins',
    'testRoundRobinAddSame': 'ITYPE adds to the list; Java removes it first, so the last token wins',
  };
  typeSafeListFamily(ItKind.eqMod, 'ITYPE', (o) => [for (final t in _list(o, 'ITYPE_LIST')) t.toUpperCase()],
      join: ',', clearLegal: false, clearDotLegal: false, skips: skips, javaOverride: const {
        'testRoundRobinAdd': ['FINGER LAKES'],
        'testRoundRobinAppend': ['FINGER LAKES'],
        'testRoundRobinAddSame': ['FINGER LAKES'],
        'testRoundRobinNoOriginal': ['TESTWP2'],
        'testRoundRobinNoMod': ['TESTWP2'],
      });
}

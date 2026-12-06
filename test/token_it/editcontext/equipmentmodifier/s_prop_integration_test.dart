// FP-123 C1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/SPropIntegrationTest.java
// (AbstractTextPropertyIntegrationTestCase; token SPROP, on EquipmentModifier; Java SpropToken). Java's write-back half of each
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
  // Java: each SPROP adds a SpecialProperty to ListKey.SPECIAL_PROPERTIES; .CLEAR removes them all.
  const skips = <String, String>{
    'testRoundRobinDotClear': 'SPROP:.CLEAR kept as a property, not a removal (SpropToken)',
    'testRoundRobinDotClearSet': 'SPROP:.CLEAR kept as a property, not a removal (SpropToken)',
    'testRoundRobinNoOriginalClear': 'SPROP:.CLEAR kept as a property, not a removal (SpropToken)',
    'testRoundRobinNoModClear': 'SPROP:.CLEAR kept as a property, not a removal (SpropToken)',
  };
  textPropertyFamily(ItKind.eqMod, 'SPROP', (o) => _list(o, 'SPROP_LIST'), clearLegal: true, skips: skips);
}

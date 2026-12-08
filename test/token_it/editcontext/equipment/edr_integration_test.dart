// FP-123 C1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/EdrIntegrationTest.java
// (AbstractIntegerIntegrationTestCase; token EDR, on Equipment; Java EdrToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: IntegerKey.EDR. The last wins; stored since FP-143 part 3.
  const skips = <String, String>{
  };
  integerFamily(ItKind.equipment, 'EDR', (o) => (o as dynamic).getInt(IntegerKey.edr) as int?,
      zero: false, negative: false, positive: true, overwrite: true, clear: false, skips: skips);
}

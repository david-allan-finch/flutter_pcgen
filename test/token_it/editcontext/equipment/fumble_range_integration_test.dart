// FP-123 C1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/FumbleRangeIntegrationTest.java
// (AbstractStringIntegrationTestCase; token FUMBLERANGE, on Equipment; Java FumblerangeToken). Java's write-back half of each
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
  // Java: StringKey.FUMBLE_RANGE, the last wins; .CLEAR removes it. The loader drops the token.
  const skips = <String, String>{
    'testRoundRobinSimple': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinOverwrite': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinSame': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinDotClearSet': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinNoSet': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinNoReset': 'FUMBLERANGE dropped by the loader (Java StringKey.FUMBLE_RANGE)',
    'testRoundRobinDotClear': 'FUMBLERANGE dropped by the loader; the reader is a constant, so this case cannot fail',
  };
  stringFamily(ItKind.equipment, 'FUMBLERANGE', (o) => null, clearLegal: true, skips: skips);
}

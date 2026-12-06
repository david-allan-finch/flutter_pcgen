// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/WieldIntegrationTest.java
// (AbstractIntegrationTestCase, 3 own; token WIELD, on Equipment; Java WieldToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/map_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;
String? _str(dynamic o, StringKey k) => (o as dynamic).getString(k) as String?;

void main() {
  tearDownIt();
  // Java: ObjectKey.WIELD, the last wins. The port keeps the text in StringKey.nameText.
  const skips = <String, String>{};
  ownCases(ItKind.equipment, 'WIELD', (o) => _str(o, StringKey.nameText), skips: skips, [
    ('testRoundRobinSimple', ['OneHanded'], ['Light'], 'Light'),
    ('testRoundRobinNoSet', null, ['TwoHanded'], 'TwoHanded'),
    ('testRoundRobinNoReset', ['Light'], [], 'Light'),
  ]);
}

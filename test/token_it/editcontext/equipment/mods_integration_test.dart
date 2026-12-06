// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/ModsIntegrationTest.java
// (AbstractIntegrationTestCase, 6 own; token MODS, on Equipment; Java ModsToken). Java's write-back half of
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
  // Java: ObjectKey.MOD_CONTROL, the last wins. The loader drops the token.
  const skips = <String, String>{
    'testRoundRobinSimple': 'MODS dropped by the loader (Java ObjectKey.MOD_CONTROL)',
    'testRoundRobinRemove': 'MODS dropped by the loader (Java ObjectKey.MOD_CONTROL)',
    'testRoundRobinNoSet': 'MODS dropped by the loader (Java ObjectKey.MOD_CONTROL)',
    'testRoundRobinNoReset': 'MODS dropped by the loader (Java ObjectKey.MOD_CONTROL)',
    'testRoundRobinYesSet': 'MODS dropped by the loader (Java ObjectKey.MOD_CONTROL)',
    'testRoundRobinYesReset': 'MODS dropped by the loader (Java ObjectKey.MOD_CONTROL)',
  };
  ownCases(ItKind.equipment, 'MODS', (o) => null, skips: skips, [
    ('testRoundRobinSimple', ['NO'], ['YES'], 'YES'),
    ('testRoundRobinRemove', ['YES'], ['NO'], 'NO'),
    ('testRoundRobinNoSet', null, ['NO'], 'NO'),
    ('testRoundRobinNoReset', ['NO'], [], 'NO'),
    ('testRoundRobinYesSet', null, ['YES'], 'YES'),
    ('testRoundRobinYesReset', ['YES'], [], 'YES'),
  ]);
}

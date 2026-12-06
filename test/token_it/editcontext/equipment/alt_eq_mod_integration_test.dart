// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/AltEqModIntegrationTest.java
// (AbstractEqModIntegrationTestCase (AbstractListIntegrationTestCase + 2 own); token ALTEQMOD, on Equipment; Java AlteqmodToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;
String? _str(dynamic o, StringKey k) => (o as dynamic).getString(k) as String?;
List<String> _read(dynamic o) => _list(o, 'ALT_EQMOD_KEYS');

void main() {
  tearDownIt();
  // Java: head 2's ListKey.EQMOD_INFO: each token adds its modifiers ('.' between
  // modifiers, '|' before a modifier's arguments). An entry here is 'key|arguments'.
  const skips = <String, String>{
    'testRoundRobinMods': 'ALTEQMOD splits at the pipe (the arguments of a modifier), Java at the dot (AlteqmodToken)',
    'testRoundRobinModsTwo': 'ALTEQMOD splits at the pipe (the arguments of a modifier), Java at the dot (AlteqmodToken)',
  };
  listFamily(ItKind.equipment, 'ALTEQMOD', _read, typeLegal: false, allLegal: false, clearLegal: false,
      clearDotLegal: false, prereqLegal: false, join: '.', skips: skips);
  // AbstractEqModIntegrationTestCase's own cases.
  ownCases(ItKind.equipment, 'ALTEQMOD', _read, skips: skips, [
    ('testRoundRobinMods', ['EQMOD2|9500'], ['EQMOD2|COST[9500]'], ['EQMOD2|9500', 'EQMOD2|COST[9500]']),
    ('testRoundRobinModsTwo', ['EQMOD2|COST[9500]PLUS[+1]'], ['EQMOD2|COST[9500]'],
        ['EQMOD2|COST[9500]PLUS[+1]', 'EQMOD2|COST[9500]']),
  ]);
}

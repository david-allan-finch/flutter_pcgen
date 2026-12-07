// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/ProficiencyIntegrationTest.java
// (AbstractIntegrationTestCase, 4 own; token PROFICIENCY, on Equipment; Java ProficiencyToken). Java's write-back half of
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
  // Java: one proficiency per kind (WEAPON_PROF, ARMOR_PROF, SHIELD_PROF), the last of a kind wins.
  // Read as Java's three keys (FP-143 part 4: WEAPON_PROF, ARMOR_PROF, SHIELD_PROF), the kinds set.
  const skips = <String, String>{}; // FP-143 part 4: all pass
  ownCases(ItKind.equipment, 'PROFICIENCY', (o) => {for (final k in const ['WEAPON', 'ARMOR', 'SHIELD']) if (_obj<String>(o, '${k}_PROF') case final v?) k: v}, skips: skips, [
    ('testRoundRobinSimple', ['ARMOR|TestWP1'], ['SHIELD|TestWP2'], {'ARMOR': 'TestWP1', 'SHIELD': 'TestWP2'}),
    ('testRoundRobinRemove', ['ARMOR|TestWP1'], ['ARMOR|TestWP2'], {'ARMOR': 'TestWP2'}),
    ('testRoundRobinNoSet', null, ['WEAPON|TestWP1'], {'WEAPON': 'TestWP1'}),
    ('testRoundRobinNoReset', ['ARMOR|TestWP1'], [], {'ARMOR': 'TestWP1'}),
  ]);
}

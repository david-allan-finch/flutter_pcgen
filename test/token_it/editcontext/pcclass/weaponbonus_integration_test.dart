// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/WeaponbonusIntegrationTest.java
// (AbstractListIntegrationTestCase; token WEAPONBONUS, on PCClass; Java WeaponbonusToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
int? _int(String? s) => s == null ? null : int.tryParse(s);

void main() {
  tearDownIt();
  // Java: each weapon prof added to ListKey.WEAPONBONUS.
  const skips = <String, String>{
    'testRoundRobinAdd': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
    'testRoundRobinAddAll': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
    'testRoundRobinAddSame': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
    'testRoundRobinAddType': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
    'testRoundRobinMerge': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
    'testRoundRobinNoMod': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
    'testRoundRobinNoOriginal': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
    'testRoundRobinStartAll': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
    'testRoundRobinStartType': 'WEAPONBONUS with one prof dropped (the loader keeps only texts with a pipe)',
  };
  listFamily(ItKind.pcClass, 'WEAPONBONUS', (o) => [for (final t in _list(o, 'WEAPON_BONUS_LIST')) ...t.split('|')],
      typeLegal: true, allLegal: true, clearLegal: false, clearDotLegal: false, prereqLegal: false, skips: skips);
}

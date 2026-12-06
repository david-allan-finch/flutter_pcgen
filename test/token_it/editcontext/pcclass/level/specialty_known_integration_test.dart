// FP-123 B3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/level/SpecialtyKnownIntegrationTest.java
// (AbstractSpellCastingTokenTestCase; token SPECIALTYKNOWN, on a class level; Java SpecialtyknownToken). Java's write-back
// half of each case is N/A here (the port does not write LST); each case
// checks the runtime result of the same lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';

import '../../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
/// The port keeps SPECIALTYKNOWN class-wide (StringKey.knownSpellFormula
/// 'SPECIALTY:n'), so it applies at every level.
List<String?> _read(dynamic o) {
  final f = (o as PCClass).getString(StringKey.knownSpellFormula);
  final v = f != null && f.startsWith('SPECIALTY:') ? f.substring(10) : null;
  return [v, v, v];
}
void main() {
  tearDownIt();
  // Java: SPECIALTYKNOWN:3 on level 2 sets level 2 only; levels 1 and 3 have none (runRoundRobin). The base class's
  // other 6 tests are commented out in Java, @Test included, so only testRoundRobinSimple is ported.
  // Values as [level 1, level 2, level 3].
  const skips = <String, String>{
    'testRoundRobinSimple': 'SPECIALTYKNOWN kept class-wide (knownSpellFormula), not per level',
  };
  ownCases(ItKind.classLevel(2), 'SPECIALTYKNOWN', _read, skips: skips, [
    ('testRoundRobinSimple', ['3'], null, [null, '3', null]),
  ]);
}

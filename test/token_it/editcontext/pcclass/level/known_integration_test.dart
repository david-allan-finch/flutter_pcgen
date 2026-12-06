// FP-123 B3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/level/KnownIntegrationTest.java
// (AbstractSpellCastingTokenTestCase; token KNOWN, on a class level; Java KnownToken). Java's write-back
// half of each case is N/A here (the port does not write LST); each case
// checks the runtime result of the same lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';

import '../../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
List<String?> _read(dynamic o) => [
  for (final l in [1, 2, 3])
    if ((o as PCClass).getKnownSlotsAt(l).isEmpty) null else o.getKnownSlotsAt(l).join(','),
];
void main() {
  tearDownIt();
  // Java: KNOWN:3 on level 2 sets level 2 only; levels 1 and 3 have none (runRoundRobin). The base class's
  // other 6 tests are commented out in Java, @Test included, so only testRoundRobinSimple is ported.
  // Values as [level 1, level 2, level 3].
  const skips = <String, String>{};
  ownCases(ItKind.classLevel(2), 'KNOWN', _read, skips: skips, [
    ('testRoundRobinSimple', ['3'], null, [null, '3', null]),
  ]);
}

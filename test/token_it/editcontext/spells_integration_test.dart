// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/SpellsIntegrationTest.java
// (own cases; token SPELLS, on Ability; Java SpellsLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'INNATE_SPELLS');

void main() {
  tearDownIt();
  // Java: each SPELLS token adds its spells (book, times, level, DC); .CLEARALL removes them all.
  const skips = <String, String>{
    'testRoundRobinClearSet': 'SPELLS .CLEARALL kept as a spell entry, not a removal (SpellsLst)',
    'testRoundRobinClearBase': 'SPELLS .CLEARALL kept as a spell entry, not a removal (SpellsLst)',
    'testRoundRobinClearMod': 'SPELLS .CLEARALL kept as a spell entry, not a removal (SpellsLst)',
    'testRoundRobinClearBoth': 'SPELLS .CLEARALL kept as a spell entry, not a removal (SpellsLst)',
    'testRoundRobinNoSetClear': 'SPELLS .CLEARALL kept as a spell entry, not a removal (SpellsLst)',
    'testRoundRobinNoResetClear': 'SPELLS .CLEARALL kept as a spell entry, not a removal (SpellsLst)',
  };
  ownCases(ItKind.feat, 'SPELLS', _read, skips: skips, [
    ('testRoundRobinSimple', ["SpellBook|TIMES=3|Fireball"], ["SpellBook|TIMES=1|Fireball|PRERACE:1,Human"], ["SpellBook|TIMES=3|Fireball", "SpellBook|TIMES=1|Fireball|PRERACE:1,Human"]),
    ('testRoundRobinNoSet', null, ["SpellBook|TIMES=1|Fireball,CL+5"], ["SpellBook|TIMES=1|Fireball,CL+5"]),
    ('testRoundRobinNoReset', ["SpellBook|TIMES=2|TIMEUNIT=Week|CASTERLEVEL=15|Fireball,CL+5|Lightning Bolt,25|!PRECLASS:1,Cleric=1|PRERACE:1,Human"], [], ["SpellBook|TIMES=2|TIMEUNIT=Week|CASTERLEVEL=15|Fireball,CL+5|Lightning Bolt,25|!PRECLASS:1,Cleric=1|PRERACE:1,Human"]),
    ('testRoundRobinClearSet', [".CLEARALL", "SpellBook|TIMES=3|Fireball"], null, ["SpellBook|TIMES=3|Fireball"]),
    ('testRoundRobinClearBase', [".CLEARALL"], ["SpellBook|TIMES=1|Fireball,CL+5"], ["SpellBook|TIMES=1|Fireball,CL+5"]),
    ('testRoundRobinClearMod', ["SpellBook|TIMES=1|Fireball,CL+5"], [".CLEARALL"], []),
    ('testRoundRobinClearBoth', [".CLEARALL"], [".CLEARALL"], []),
    ('testRoundRobinNoSetClear', null, [".CLEARALL"], []),
    ('testRoundRobinNoResetClear', [".CLEARALL"], [], []),
  ]);
}

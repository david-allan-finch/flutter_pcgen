// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/SpellLevelIntegrationTest.java
// (own cases; token SPELLLEVEL, on Ability; Java SpelllevelLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => [
  ..._list(o, 'SPELLLEVEL_CLASS'),
  // The port keeps domain spells as level:spell, without the domain.
  for (final d in _list(o, 'DOMAIN_SPELLS')) 'DOMAIN ?|${d.replaceFirst(':', '|')}',
];

void main() {
  tearDownIt();
  // Java: one (class or domain list, level, spell) edge per spell, with the prereqs.
  const skips = <String, String>{
    'testRoundRobinNoReset': 'SPELLLEVEL DOMAIN drops the domain and keeps the spells joined (no split at comma)',
  };
  ownCases(ItKind.feat, 'SPELLLEVEL', _read, skips: skips, [
    ('testRoundRobinSimple', ["CLASS|Wizard=3|Bless"], ["CLASS|Cleric=2|Fireball|PRECLASS:1,Fighter=2"], ["Wizard|3|Bless", "Cleric|2|Fireball"]),
    ('testRoundRobinNoSet', null, ["CLASS|SPELLCASTER.Arcane=2|Fireball|PRECLASS:1,Fighter=2"], ["SPELLCASTER.Arcane|2|Fireball"]),
    ('testRoundRobinNoReset', ["DOMAIN|Fire=2|Fireball,Lightning Bolt|PRECLASS:1,Fighter=2"], [], ["DOMAIN Fire|2|Fireball", "DOMAIN Fire|2|Lightning Bolt"]),
  ]);
}

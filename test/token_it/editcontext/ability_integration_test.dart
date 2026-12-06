// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/AbilityIntegrationTest.java
// (own cases; token ABILITY, on Ability; Java AbilityLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The port's entries as category|nature|item (prereqs left out).
List<String> _read(dynamic o) => [for (final e in _list(o, 'ABILITY_TOKEN_ENTRIES')) e.split('|').take(3).join('|')];

void main() {
  tearDownIt();
  // Java: one list per category and nature; .CLEAR (first) empties it, .CLEAR.x removes x.
  const skips = <String, String>{
    'testRoundRobinRemove': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
    'testRoundRobinMixed': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
    'testRoundRobinNoSetDotClear': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
    'testRoundRobinNoResetDotClear': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
    'testRoundRobinMixedClearDot': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
    'testRoundRobinMixedDotClear': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
    'testRoundRobinNoSetClear': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
    'testRoundRobinNoResetClear': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
    'testRoundRobinClearOrder': 'ABILITY .CLEAR and .CLEAR.x kept as ability keys, not a clear or removal (AbilityLst)',
  };
  ownCases(ItKind.feat, 'ABILITY', _read, skips: skips, [
    ('testRoundRobinSimple', ["FEAT|NORMAL|Abil1"], ["FEAT|VIRTUAL|TYPE=TestType"], ["FEAT|NORMAL|Abil1", "FEAT|VIRTUAL|TYPE=TestType"]),
    ('testRoundRobinRemove', ["FEAT|VIRTUAL|Abil1|Abil2"], ["FEAT|VIRTUAL|.CLEAR.Abil2"], ["FEAT|VIRTUAL|Abil1"]),
    ('testRoundRobinMixed', ["FEAT|VIRTUAL|.CLEAR.Abil2|Abil1"], ["FEAT|AUTOMATIC|.CLEAR.Abil1|Abil2"], ["FEAT|VIRTUAL|Abil1", "FEAT|AUTOMATIC|Abil2"]),
    ('testRoundRobinNoSet', null, ["FEAT|VIRTUAL|Abil1|Abil2"], ["FEAT|VIRTUAL|Abil1", "FEAT|VIRTUAL|Abil2"]),
    ('testRoundRobinNoReset', ["FEAT|VIRTUAL|Abil1|Abil2"], [], ["FEAT|VIRTUAL|Abil1", "FEAT|VIRTUAL|Abil2"]),
    ('testRoundRobinNoSetDotClear', null, ["FEAT|VIRTUAL|.CLEAR.Abil2"], []),
    ('testRoundRobinNoResetDotClear', ["FEAT|VIRTUAL|.CLEAR.Abil2"], [], []),
    ('testRoundRobinMixedClearDot', ["FEAT|VIRTUAL|.CLEAR"], ["FEAT|VIRTUAL|.CLEAR.Abil2"], []),
    ('testRoundRobinMixedDotClear', ["FEAT|VIRTUAL|.CLEAR.Abil2"], ["FEAT|VIRTUAL|.CLEAR"], []),
    ('testRoundRobinNoSetClear', null, ["FEAT|VIRTUAL|.CLEAR"], []),
    ('testRoundRobinNoResetClear', ["FEAT|VIRTUAL|.CLEAR"], [], []),
    ('testRoundRobinClearOrder', ["FEAT|VIRTUAL|.CLEAR", "FEAT|VIRTUAL|Abil1|Abil2"], ["FEAT|VIRTUAL|.CLEAR"], []),
  ]);
}

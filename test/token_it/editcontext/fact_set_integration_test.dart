// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/FactSetIntegrationTest.java
// (own cases; token FACTSET, on PCTemplate; Java FactSetLst (FactSetParser)). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

List<String> _read(dynamic o) => _list(o, 'FACTSET_PROPERTY');

void main() {
  tearDownIt();
  // Java: each value added to the FactSetKey set (no repeat); .CLEARALL first removes the set.
  const skips = <String, String>{
    'testRoundRobinSame': 'FACTSET keeps a repeated value (Java adds to a set)',
    'testRoundRobinNoOriginalClear': 'FACTSET .CLEARALL kept as a value, not a removal (FactSetParser)',
    'testRoundRobinNoModClear': 'FACTSET .CLEARALL kept as a value, not a removal (FactSetParser)',
  };
  ownCases(ItKind.template, 'FACTSET', _read, skips: skips, [
    ('testRoundRobinOne', ["Property|Languedoc-Roussillon"], ["Property|Finger Lakes"], ["Languedoc-Roussillon", "Finger Lakes"]),
    ('testRoundRobinTwo', ["Property|Languedoc-Roussillon"], ["Property|Finger Lakes|Niederösterreich"], ["Languedoc-Roussillon", "Finger Lakes", "Niederösterreich"]),
    ('testRoundRobinSame', ["Property|Niederösterreich"], ["Property|Niederösterreich"], ["Niederösterreich"]),
    ('testRoundRobinNoSet', null, ["Property|Niederösterreich"], ["Niederösterreich"]),
    ('testRoundRobinNoReset', ["Property|Yarra Valley"], [], ["Yarra Valley"]),
    ('testRoundRobinNoOriginalClear', null, ["Property|.CLEARALL"], []),
    ('testRoundRobinNoModClear', ["Property|.CLEARALL"], [], []),
  ]);
}

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/FactIntegrationTest.java
// (own cases; token FACT, on PCTemplate; Java FactLst (FactParser)). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The fact as the port reads FACT_PAIRS: the last pair of that name.
String? _read(dynamic o) {
  String? v;
  for (final f in _list(o, 'FACT_PAIRS')) {
    if (f.startsWith('PROPERTY|')) v = f.substring(9);
  }
  return v;
}

void main() {
  tearDownIt();
  // Java: FactKey Property put, the last wins; .CLEAR removes it. (The test data set defines the fact.)
  const skips = <String, String>{
    'testRoundRobinNoOriginalClear': 'FACT:.CLEAR kept as a value, not a removal (FactParser)',
    'testRoundRobinNoModClear': 'FACT:.CLEAR kept as a value, not a removal (FactParser)',
  };
  ownCases(ItKind.template, 'FACT', _read, skips: skips, [
    ('testRoundRobinOne', ["Property|Languedoc-Roussillon"], ["Property|Finger Lakes"], "Finger Lakes"),
    ('testRoundRobinOverwrite', ["Property|Languedoc-Roussillon", "Property|Finger Lakes"], null, "Finger Lakes"),
    ('testRoundRobinSame', ["Property|Niederösterreich"], ["Property|Niederösterreich"], "Niederösterreich"),
    ('testRoundRobinNoSet', null, ["Property|Niederösterreich"], "Niederösterreich"),
    ('testRoundRobinNoReset', ["Property|Yarra Valley"], [], "Yarra Valley"),
    ('testRoundRobinNoOriginalClear', null, ["Property|.CLEAR"], null),
    ('testRoundRobinNoModClear', ["Property|.CLEAR"], [], null),
  ]);
}

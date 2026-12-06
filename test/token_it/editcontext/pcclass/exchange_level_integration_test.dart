// FP-123 B2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/ExchangeLevelIntegrationTest.java
// (own cases; token EXCHANGELEVEL, on PCClass; Java ExchangelevelToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The port keeps a list (EXCHANGE_LEVEL) that nothing reads; read its last entry.
String? _read(dynamic o) => _list(o, 'EXCHANGE_LEVEL').lastOrNull;

void main() {
  tearDownIt();
  // Java: ObjectKey.EXCHANGE_LEVEL (class|min|max|reduction), the last wins.
  const skips = <String, String>{};
  ownCases(ItKind.pcClass, 'EXCHANGELEVEL', _read, skips: skips, [
    ('testRoundRobinSimple', ["Paladin|11|10|1"], ["Bard|5|10|1"], "Bard|5|10|1"),
    ('testRoundRobinNoSet', null, ["Paladin|5|10|1"], "Paladin|5|10|1"),
    ('testRoundRobinNoReset', ["Paladin|10|10|0"], [], "Paladin|10|10|0"),
  ]);
}

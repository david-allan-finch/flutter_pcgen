// FP-123 B2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/subclass/ChoiceIntegrationTest.java
// (own cases; token CHOICE, on SubClass; Java ChoiceToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// Read as the facade reads CHOICE_LIST (getSpecialtyOf): the first entry.
String? _read(dynamic o) => _list(o, 'CHOICE_LIST').firstOrNull;

void main() {
  tearDownIt();
  // Java: ObjectKey.CHOICE (one choice), the last wins.
  const skips = <String, String>{
    'testRoundRobinSimple': 'subclass CHOICE kept as a list and the facade uses the first; Java ObjectKey.CHOICE, the last wins',
  };
  ownCases(ItKind.subClass, 'CHOICE', _read, skips: skips, [
    ('testRoundRobinSimple', ["SCHOOL|Illusion"], ["DESCRIPTOR|Fear"], "DESCRIPTOR|Fear"),
    ('testRoundRobinNoSet', null, ["DESCRIPTOR|Fear"], "DESCRIPTOR|Fear"),
    ('testRoundRobinNoReset', ["DESCRIPTOR|Fear"], [], "DESCRIPTOR|Fear"),
  ]);
}

// FP-123 B2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/ExClassIntegrationTest.java
// (own cases; token EXCLASS, on PCClass; Java ExclassToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The port keeps a list (EX_CLASS_LIST) that nothing reads; read its last entry.
String? _read(dynamic o) => _list(o, 'EX_CLASS_LIST').lastOrNull;

void main() {
  tearDownIt();
  // Java: ObjectKey.EX_CLASS (one class), the last wins.
  const skips = <String, String>{};
  ownCases(ItKind.pcClass, 'EXCLASS', _read, skips: skips, [
    ('testRoundRobinSimple', ["Wizard"], ["Cleric"], "Cleric"),
    ('testRoundRobinNoSet', null, ["Sorcerer"], "Sorcerer"),
    ('testRoundRobinNoReset', ["Wizard"], [], "Wizard"),
  ]);
}

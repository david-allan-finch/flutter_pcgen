// FP-123 B2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/VisibleIntegrationTest.java
// (own cases; token VISIBLE, on PCClass; Java VisibleToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

String? _read(dynamic o) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<String>('VISIBLE')) as String?;

void main() {
  tearDownIt();
  // Java: ObjectKey.VISIBILITY (YES default, NO hidden), the last wins.
  const skips = <String, String>{};
  ownCases(ItKind.pcClass, 'VISIBLE', _read, skips: skips, [
    ('testRoundRobinSimple', ["YES"], ["NO"], "NO"),
    ('testRoundRobinNoSet', null, ["NO"], "NO"),
    ('testRoundRobinNoReset', ["YES"], [], "YES"),
  ]);
}

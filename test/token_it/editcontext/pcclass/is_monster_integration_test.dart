// FP-123 B2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/IsMonsterIntegrationTest.java
// (own cases; token ISMONSTER, on PCClass; Java IsmonsterToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The port does not store a class ISMONSTER (it lands in EXTRA_TOKENS_MAP, unread).
bool? _read(dynamic o) => null;

void main() {
  tearDownIt();
  // Java: ObjectKey.IS_MONSTER (YES/NO), the last wins.
  const skips = <String, String>{
    'testRoundRobinSimple': 'class ISMONSTER not stored, fixed by FP-132 (isMonsterFlag)',
    'testRoundRobinRemove': 'class ISMONSTER not stored, fixed by FP-132 (isMonsterFlag)',
    'testRoundRobinNoSet': 'class ISMONSTER not stored, fixed by FP-132 (isMonsterFlag)',
    'testRoundRobinNoReset': 'class ISMONSTER not stored, fixed by FP-132 (isMonsterFlag)',
    'testRoundRobinYesSet': 'class ISMONSTER not stored, fixed by FP-132 (isMonsterFlag)',
    'testRoundRobinYesReset': 'class ISMONSTER not stored, fixed by FP-132 (isMonsterFlag)',
  };
  ownCases(ItKind.pcClass, 'ISMONSTER', _read, skips: skips, [
    ('testRoundRobinSimple', ["NO"], ["YES"], true),
    ('testRoundRobinRemove', ["YES"], ["NO"], false),
    ('testRoundRobinNoSet', null, ["NO"], false),
    ('testRoundRobinNoReset', ["NO"], [], false),
    ('testRoundRobinYesSet', null, ["YES"], true),
    ('testRoundRobinYesReset', ["YES"], [], true),
  ]);
}

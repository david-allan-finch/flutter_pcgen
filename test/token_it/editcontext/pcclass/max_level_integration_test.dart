// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/MaxLevelIntegrationTest.java
// (AbstractIntegerIntegrationTestCase + 4 own; token MAXLEVEL, on PCClass; Java MaxlevelToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
int? _int(String? s) => s == null ? null : int.tryParse(s);
int? _read(dynamic o) => (o as dynamic).getInt(IntegerKey.levelLimit) as int?;

void main() {
  tearDownIt();
  // Java: IntegerKey.LEVEL_LIMIT, the last wins; NOLIMIT is Constants.NO_LEVEL_LIMIT (-1).
  const skips = <String, String>{};
  integerFamily(ItKind.pcClass, 'MAXLEVEL', _read, zero: false, negative: false, positive: true, overwrite: true, clear: false, skips: skips);
  // MaxLevelIntegrationTest's own cases.
  ownCases(ItKind.pcClass, 'MAXLEVEL', _read, skips: skips, [
    ('testRoundRobinSimpleNo', ['NOLIMIT'], ['15'], 15),
    ('testRoundRobinRemove', ['6'], ['NOLIMIT'], -1),
    ('testRoundRobinNoLimitSet', null, ['NOLIMIT'], -1),
    ('testRoundRobinNoLimitReset', ['NOLIMIT'], [], -1),
  ]);
}

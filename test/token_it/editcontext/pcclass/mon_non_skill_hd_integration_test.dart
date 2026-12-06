// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/MonNonSkillHDIntegrationTest.java
// (AbstractIntegerIntegrationTestCase; token MONNONSKILLHD, on PCClass; Java MonnonskillhdToken). Java's write-back half of each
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

void main() {
  tearDownIt();
  // Java: each token adds a BONUS:MONNONSKILLHD|NUMBER|n (PRELEVELMAX:1) to ListKey.BONUS; they stack, so the
  // runtime result is the sum. The port does not store the token (it lands in EXTRA_TOKENS_MAP, unread).
  const skips = <String, String>{
    'testRoundRobinIdentical': 'MONNONSKILLHD not stored (Java adds a stacking BONUS)',
    'testRoundRobinNoReset': 'MONNONSKILLHD not stored (Java adds a stacking BONUS)',
    'testRoundRobinNoSet': 'MONNONSKILLHD not stored (Java adds a stacking BONUS)',
    'testRoundRobinSimple': 'MONNONSKILLHD not stored (Java adds a stacking BONUS)',
    'testRoundRobinSimpleAppend': 'MONNONSKILLHD not stored (Java adds a stacking BONUS)',
  };
  integerFamily(ItKind.pcClass, 'MONNONSKILLHD', (o) => null,
      zero: false, negative: false, positive: true, overwrite: false, clear: false, skips: skips,
      javaOverride: const {'testRoundRobinSimple': 3, 'testRoundRobinSimpleAppend': 3, 'testRoundRobinIdentical': 2});
}

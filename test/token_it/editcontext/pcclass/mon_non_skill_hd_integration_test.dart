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

import 'package:flutter_pcgen/src/rules/parsed_bonus.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
int? _int(String? s) => s == null ? null : int.tryParse(s);

int? _sum(dynamic o, String category) {
  final bonuses = [
    for (final b in (o as dynamic).getSafeListFor(ListKey.getConstant<ParsedBonus>('PARSED_BONUS')) as List)
      if ((b as ParsedBonus).category == category) b
  ];
  return bonuses.isEmpty ? null : bonuses.fold<int>(0, (n, b) => n + int.parse(b.formula));
}

void main() {
  tearDownIt();
  // Java: each token adds a BONUS:MONNONSKILLHD|NUMBER|n (PRELEVELMAX:1) to ListKey.BONUS; they stack, so the
  // runtime result is the sum. The port adds a ParsedBonus to PARSED_BONUS (FP-143 part 4); read as the sum.
  const skips = <String, String>{}; // FP-143 part 4: all pass
  integerFamily(ItKind.pcClass, 'MONNONSKILLHD', (o) => _sum(o, 'MONNONSKILLHD'),
      zero: false, negative: false, positive: true, overwrite: false, clear: false, skips: skips,
      javaOverride: const {'testRoundRobinSimple': 3, 'testRoundRobinSimpleAppend': 3, 'testRoundRobinIdentical': 2});
}

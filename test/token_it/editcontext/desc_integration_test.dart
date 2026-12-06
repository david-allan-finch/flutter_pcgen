// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/DescIntegrationTest.java
// (AbstractTypeSafeListIntegrationTestCase; token DESC, on Ability). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

/// Java ListKey.DESCRIPTION: each DESC is one Description, written back as
/// its PCC text ("text|var"). The port keeps one description string.
List<String> _read(dynamic o) {
  final d = (o as dynamic).getString(StringKey.description) as String?;
  return d == null || d.isEmpty ? const [] : [d];
}

void main() {
  tearDownIt();
  // Java DescLst: "a|b" is one Description (text a, variable b); .CLEAR
  // empties the list; .CLEAR.x removes each entry its text matches (regex
  // find, ConsolidatedObjectCommitStrategy.removePatternFromList).
  typeSafeListFamily(ItKind.feat, 'DESC', _read,
      join: '|', clearLegal: true, clearDotLegal: true, skips: const {
        'testRoundRobinAdd': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinAppend': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinClear': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinAddSame': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinDotClearJoinedOne': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinDotClearJoinedTwo': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinDotClearSecond': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinDoubleDotClear': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinUselessDotClear': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinDotClearDot': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinUselessDotClearDot': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
        'testRoundRobinDotClearDotAll': 'DESC is one string, not Java list of Descriptions (.CLEAR, .CLEAR.x, each DESC added)',
      },
      javaOverride: const {
        'testRoundRobinDotClearJoinedOne': ['.CLEAR|TestWP2', 'TestWP1'],
        'testRoundRobinDotClearJoinedTwo': ['TestWP1', '.CLEAR|TestWP2'],
        'testRoundRobinDotClearDot': [],
        'testRoundRobinUselessDotClearDot': ['TestWP1|TestWP2'],
        'testRoundRobinDotClearDotAll': [],
      });
}

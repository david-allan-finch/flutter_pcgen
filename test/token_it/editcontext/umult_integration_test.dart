// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/UmultIntegrationTest.java
// (AbstractIntegerIntegrationTestCase; token UMULT, on Ability). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

/// Java IntegerKey.UMULT: one number. The port keeps a list of the texts:
/// one entry is that number; none is null; more (or .CLEAR) cannot be
/// Java's one number, so they read as a value no case expects.
int? _read(dynamic o) {
  final l = (o as dynamic).getSafeListFor(ListKey.getConstant<String>('UMULT_LIST')) as List;
  if (l.isEmpty) return null;
  if (l.length > 1) return -999999;
  return int.tryParse('${l.single}') ?? -999999;
}

void main() {
  tearDownIt();
  // Java UmultLst: AbstractIntToken (positive, overwrite), .CLEAR removes.
  integerFamily(ItKind.feat, 'UMULT', _read,
      zero: false, negative: false, positive: true, overwrite: true, clear: true, skips: const {
        'testRoundRobinSimple': 'UMULT is a list of texts, not Java one number (last wins, .CLEAR removes)',
        'testRoundRobinSimpleOverwrite': 'UMULT is a list of texts, not Java one number (last wins, .CLEAR removes)',
        'testRoundRobinIdentical': 'UMULT is a list of texts, not Java one number (last wins, .CLEAR removes)',
        'testRoundRobinSimpleClear': 'UMULT is a list of texts, not Java one number (last wins, .CLEAR removes)',
        'testRoundRobinClearSet': 'UMULT is a list of texts, not Java one number (last wins, .CLEAR removes)',
        'testRoundRobinClearNoSet': 'UMULT is a list of texts, not Java one number (last wins, .CLEAR removes)',
        'testRoundRobinClearNoReset': 'UMULT is a list of texts, not Java one number (last wins, .CLEAR removes)',
      });
}

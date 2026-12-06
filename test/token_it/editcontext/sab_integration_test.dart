// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/SabIntegrationTest.java
// (AbstractTypeSafeListIntegrationTestCase; token SAB, on Ability). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

import 'package:flutter_pcgen/src/core/special_ability.dart';

List<String> _read(dynamic o) => [
      for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<SpecialAbility>('SAB')) as List)
        (s as SpecialAbility).getKeyName(),
    ];

void main() {
  tearDownIt();
  // Java SabLst: each SAB one SpecialAbility; ".CLEAR|x" empties the list
  // and adds x; no .CLEAR. form.
  typeSafeListFamily(ItKind.feat, 'SAB', _read,
      join: '|', clearLegal: true, clearDotLegal: false, skips: const {});
}

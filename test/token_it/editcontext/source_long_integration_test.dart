// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/SourceLongIntegrationTest.java
// (AbstractStringIntegrationTestCase; token SOURCELONG, on Deity). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

void main() {
  tearDownIt();
  // Java: AbstractStringToken (put the value; the last wins), clear not legal.
  stringFamily(ItKind.deity, 'SOURCELONG', (o) => (o as dynamic).getString(StringKey.sourceLong) as String?, clearLegal: false, skips: const {});
}

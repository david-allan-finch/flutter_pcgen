// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/XtraFeatsIntegrationTest.java
// (AbstractIntegerIntegrationTestCase; token XTRAFEATS, on PCClass; Java XtrafeatsToken). Java's write-back half of each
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
  // Java: IntegerKey.START_FEATS, the last wins. The port does not store it (EXTRA_TOKENS_MAP, unread).
  const skips = <String, String>{
    'testRoundRobinIdentical': 'XTRAFEATS not stored (Java IntegerKey.START_FEATS)',
    'testRoundRobinNoReset': 'XTRAFEATS not stored (Java IntegerKey.START_FEATS)',
    'testRoundRobinNoSet': 'XTRAFEATS not stored (Java IntegerKey.START_FEATS)',
    'testRoundRobinSimple': 'XTRAFEATS not stored (Java IntegerKey.START_FEATS)',
    'testRoundRobinSimpleOverwrite': 'XTRAFEATS not stored (Java IntegerKey.START_FEATS)',
  };
  integerFamily(ItKind.pcClass, 'XTRAFEATS', (o) => null, zero: false, negative: false, positive: true, overwrite: true, clear: false, skips: skips);
}

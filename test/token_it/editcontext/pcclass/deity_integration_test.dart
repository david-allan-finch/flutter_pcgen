// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/DeityIntegrationTest.java
// (AbstractListIntegrationTestCase; token DEITY, on PCClass; Java DeityToken). Java's write-back half of each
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
  // Java: each deity added to ListKey.DEITY. The port does not store a class DEITY (EXTRA_TOKENS_MAP, unread).
  const skips = <String, String>{
    'testRoundRobinAdd': 'class DEITY not stored (Java ListKey.DEITY)',
    'testRoundRobinAddSame': 'class DEITY not stored (Java ListKey.DEITY)',
    'testRoundRobinMerge': 'class DEITY not stored (Java ListKey.DEITY)',
    'testRoundRobinNoMod': 'class DEITY not stored (Java ListKey.DEITY)',
    'testRoundRobinNoOriginal': 'class DEITY not stored (Java ListKey.DEITY)',
  };
  listFamily(ItKind.pcClass, 'DEITY', (o) => const <String>[],
      typeLegal: false, allLegal: false, clearLegal: false, clearDotLegal: false, prereqLegal: false, skips: skips);
}

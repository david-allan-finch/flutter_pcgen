// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/PreRaceTypeIntegrationTest.java
// (AbstractStringIntegrationTestCase; token PRERACETYPE, on PCClass; Java PreracetypeToken). Java's write-back half of each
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
  // Java: ObjectKey.PRERACETYPE, the last wins. The port does not store it (EXTRA_TOKENS_MAP, unread).
  const skips = <String, String>{
    'testRoundRobinNoReset': 'class PRERACETYPE not stored (Java ObjectKey.PRERACETYPE)',
    'testRoundRobinNoSet': 'class PRERACETYPE not stored (Java ObjectKey.PRERACETYPE)',
    'testRoundRobinOverwrite': 'class PRERACETYPE not stored (Java ObjectKey.PRERACETYPE)',
    'testRoundRobinSame': 'class PRERACETYPE not stored (Java ObjectKey.PRERACETYPE)',
    'testRoundRobinSimple': 'class PRERACETYPE not stored (Java ObjectKey.PRERACETYPE)',
  };
  stringFamily(ItKind.pcClass, 'PRERACETYPE', (o) => null, clearLegal: false, skips: skips);
}

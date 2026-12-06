// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/SkillListIntegrationTest.java
// (AbstractListIntegrationTestCase; token SKILLLIST, on PCClass; Java SkilllistToken). Java's write-back half of each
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
  // Java: ObjectKey.SKILLLIST_CHOICE: "n|list|list" is one choice, put, so the last token wins (isMerge false).
  // The port ignores the token on a class line.
  const skips = <String, String>{
    'testRoundRobinAdd': 'class SKILLLIST not stored (Java ObjectKey.SKILLLIST_CHOICE)',
    'testRoundRobinAddAll': 'class SKILLLIST not stored (Java ObjectKey.SKILLLIST_CHOICE)',
    'testRoundRobinAddSame': 'class SKILLLIST not stored (Java ObjectKey.SKILLLIST_CHOICE)',
    'testRoundRobinNoMod': 'class SKILLLIST not stored (Java ObjectKey.SKILLLIST_CHOICE)',
    'testRoundRobinNoOriginal': 'class SKILLLIST not stored (Java ObjectKey.SKILLLIST_CHOICE)',
    'testRoundRobinStartAll': 'class SKILLLIST not stored (Java ObjectKey.SKILLLIST_CHOICE)',
  };
  listFamily(ItKind.pcClass, 'SKILLLIST', (o) => const <String>[], prefix: '1|', merge: false, overwrite: true,
      typeLegal: false, allLegal: true, clearLegal: false, clearDotLegal: false, prereqLegal: false, skips: skips);
}

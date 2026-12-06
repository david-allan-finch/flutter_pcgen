// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/SpellListIntegrationTest.java
// (AbstractListIntegrationTestCase; token SPELLLIST, on PCClass; Java SpelllistToken). Java's write-back half of each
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
  // Java: ObjectKey.SPELLLIST_CHOICE: "n|list|list" is one choice, put, so the last token wins (isMerge false).
  // The port ignores the token on a class line.
  const skips = <String, String>{
    'testRoundRobinAdd': 'class-line SPELLLIST ignored (Java ObjectKey.SPELLLIST_CHOICE)',
    'testRoundRobinAddAll': 'class-line SPELLLIST ignored (Java ObjectKey.SPELLLIST_CHOICE)',
    'testRoundRobinAddSame': 'class-line SPELLLIST ignored (Java ObjectKey.SPELLLIST_CHOICE)',
    'testRoundRobinNoMod': 'class-line SPELLLIST ignored (Java ObjectKey.SPELLLIST_CHOICE)',
    'testRoundRobinNoOriginal': 'class-line SPELLLIST ignored (Java ObjectKey.SPELLLIST_CHOICE)',
    'testRoundRobinStartAll': 'class-line SPELLLIST ignored (Java ObjectKey.SPELLLIST_CHOICE)',
  };
  listFamily(ItKind.pcClass, 'SPELLLIST', (o) => const <String>[], prefix: '1|', merge: false, overwrite: true,
      typeLegal: false, allLegal: true, clearLegal: false, clearDotLegal: false, prereqLegal: false, skips: skips);
}

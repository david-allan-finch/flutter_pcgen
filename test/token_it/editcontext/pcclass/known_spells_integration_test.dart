// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/KnownSpellsIntegrationTest.java
// (AbstractListIntegrationTestCase; token KNOWNSPELLS, on PCClass; Java KnownspellsToken). Java's write-back half of each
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
  // Java: each filter added to ListKey.KNOWN_SPELLS; .CLEARALL removes the list. (The Java file's 3 own
  // tests are commented out, @Test too, so there are none to port.)
  const skips = <String, String>{};
  listFamily(ItKind.pcClass, 'KNOWNSPELLS', (o) => _list(o, 'KNOWN_SPELL_FILTERS'), clear: '.CLEARALL',
      typeLegal: true, allLegal: false, clearLegal: true, clearDotLegal: false, prereqLegal: false, skips: skips);
}

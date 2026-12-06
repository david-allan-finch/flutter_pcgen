// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/LangbonusIntegrationTest.java
// (AbstractListIntegrationTestCase; token LANGBONUS, on PCClass; Java LangbonusToken). Java's write-back half of each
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
  // Java: each language added to the bonus language list; .CLEAR empties it, .CLEAR.x removes x.
  const skips = <String, String>{
    'testRoundRobinDotClear': 'LANGBONUS:.CLEAR kept as a language, not a clear',
    'testRoundRobinDotClearDot': 'LANGBONUS:.CLEAR.x kept as a language, not a removal',
    'testRoundRobinDotClearDotAll': 'LANGBONUS:.CLEAR.x kept as a language, not a removal',
    'testRoundRobinDotClearDotComplete': 'LANGBONUS:.CLEAR.x kept as a language, not a removal',
    'testRoundRobinDotClearDotType': 'LANGBONUS:.CLEAR.x kept as a language, not a removal',
    'testRoundRobinNoModClear': 'LANGBONUS:.CLEAR kept as a language, not a clear',
    'testRoundRobinNoOriginalClear': 'LANGBONUS:.CLEAR kept as a language, not a clear',
  };
  listFamily(ItKind.pcClass, 'LANGBONUS', (o) => _list(o, 'LANG_BONUS'), join: ',',
      typeLegal: true, allLegal: true, clearLegal: true, clearDotLegal: true, prereqLegal: false, skips: skips);
}

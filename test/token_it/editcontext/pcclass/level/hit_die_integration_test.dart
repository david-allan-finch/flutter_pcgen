// FP-123 B3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/level/HitDieIntegrationTest.java
// (AbstractIntegerIntegrationTestCase; token HITDIE, on a class level; Java HitdieLst). Java's write-back
// half of each case is N/A here (the port does not write LST); each case
// checks the runtime result of the same lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';

import '../../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

void main() {
  tearDownIt();
  // Java: the level's hit die (ObjectKey.HITDIE), the last wins. The port keeps the text on the level object.
  const skips = <String, String>{};
  integerFamily(ItKind.classLevel(1), 'HITDIE',
      (o) => int.tryParse((o as PCClass).getOriginalClassLevel(1).getString(StringKey.hdFormula) ?? ''),
      zero: false, negative: false, positive: true, overwrite: true, clear: false, skips: skips);
}

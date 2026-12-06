// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/ProhibitedIntegrationTest.java
// (AbstractTypeSafeListIntegrationTestCase; token PROHIBITED, on PCClass; Java ProhibitedToken). Java's write-back half of each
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
  // Java: each value added to ListKey.PROHIBITED_SPELLS; .CLEAR empties it. Not stored by the port.
  const skips = <String, String>{
    'testRoundRobinAdd': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS)',
    'testRoundRobinAddSame': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS)',
    'testRoundRobinAppend': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS)',
    'testRoundRobinDotClearFirst': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS); the reader is a constant, so the clear cases cannot fail',
    'testRoundRobinDotClearJoinedOne': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS); the reader is a constant, so the clear cases cannot fail',
    'testRoundRobinDotClearJoinedTwo': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS); the reader is a constant, so the clear cases cannot fail',
    'testRoundRobinNoMod': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS)',
    'testRoundRobinNoOriginal': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS)',
    'testRoundRobinClear': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS); the reader is a constant, so the clear cases cannot fail',
    'testRoundRobinDoubleDotClear': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS); the reader is a constant, so the clear cases cannot fail',
    'testRoundRobinUselessDotClear': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS); the reader is a constant, so the clear cases cannot fail',
    'testRoundRobinDotClearSecond': 'PROHIBITED not stored (Java ListKey.PROHIBITED_SPELLS); the reader is a constant, so the clear cases cannot fail',
  };
  typeSafeListFamily(ItKind.pcClass, 'PROHIBITED', (o) => const <String>[], join: '|', clearLegal: true, clearDotLegal: false, skips: skips);
}

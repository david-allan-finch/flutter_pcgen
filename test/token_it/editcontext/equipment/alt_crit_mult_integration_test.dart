// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/AltCritMultIntegrationTest.java
// (AbstractCritMultIntegrationTestCase; token ALTCRITMULT, on Equipment; Java AltcritmultToken). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/map_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;
String? _str(dynamic o, StringKey k) => (o as dynamic).getString(k) as String?;
int? _cm(String? s) => s == '-' ? -1 : (s != null && s.startsWith('x') ? int.tryParse(s.substring(1)) : null);

void main() {
  tearDownIt();
  // Java: head 2's IntegerKey.CRIT_MULT ('xN' gives N, '-' gives -1), the last wins.
  // The port keeps the text in StringKey.altText; _cm reads it as Java's number.
  const skips = <String, String>{};
  ownCases(ItKind.equipment, 'ALTCRITMULT', (o) => _cm(_str(o, StringKey.altText)), skips: skips, [
    ('testRoundRobinSimple', ['x3'], ['x4'], 4),
    ('testRoundRobinRemove', ['x3'], ['-'], -1),
    ('testRoundRobinAdd', ['-'], ['x2'], 2),
    ('testRoundRobinNoSet', null, ['x2'], 2),
    ('testRoundRobinNoReset', ['x5'], [], 5),
    ('testRoundRobinSpecNoSet', null, ['-'], -1),
    ('testRoundRobinSpecNoReset', ['-'], [], -1),
  ]);
}

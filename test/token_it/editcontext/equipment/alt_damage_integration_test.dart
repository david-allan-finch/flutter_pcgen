// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/AltDamageIntegrationTest.java
// (AbstractDamageIntegrationTestCase; token ALTDAMAGE, on Equipment; Java AltdamageToken). Java's write-back half of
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

void main() {
  tearDownIt();
  // Java: head 2's StringKey.DAMAGE, the last wins. The port keeps it in StringKey.damageOverride.
  const skips = <String, String>{};
  ownCases(ItKind.equipment, 'ALTDAMAGE', (o) => _str(o, StringKey.damageOverride), skips: skips, [
    ('testRoundRobinSimple', ['3'], ['1d4'], '1d4'),
    ('testRoundRobinRemove', ['1d4+1'], ['-'], '-'),
    ('testRoundRobinAdd', ['-'], ['2d4'], '2d4'),
    ('testRoundRobinNoSet', null, ['1d6+2'], '1d6+2'),
    ('testRoundRobinNoReset', ['1d10-1'], [], '1d10-1'),
    ('testRoundRobinSpecNoSet', null, ['-'], '-'),
    ('testRoundRobinSpecNoReset', ['-'], [], '-'),
  ]);
}

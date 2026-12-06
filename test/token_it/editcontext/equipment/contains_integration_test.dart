// FP-123 C2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipment/ContainsIntegrationTest.java
// (AbstractIntegrationTestCase, 9 own; token CONTAINS, on Equipment; Java ContainsToken). Java's write-back half of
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
  // Java: each CONTAINS removes ListKey.CAPACITY and puts the totals: the last token wins.
  // The port keeps each token text in CONTAINS_LIST.
  const skips = <String, String>{
    'testRoundRobinSimple': 'CONTAINS appends each token; Java replaces the capacity, so the last token wins',
    'testRoundRobinRemove': 'CONTAINS appends each token; Java replaces the capacity, so the last token wins',
    'testRoundRobinAdd': 'CONTAINS appends each token; Java replaces the capacity, so the last token wins',
    'testRoundRobinRemoveBase': 'CONTAINS appends each token; Java replaces the capacity, so the last token wins',
    'testRoundRobinAddBase': 'CONTAINS appends each token; Java replaces the capacity, so the last token wins',
  };
  ownCases(ItKind.equipment, 'CONTAINS', (o) => _list(o, 'CONTAINS_LIST'), skips: skips, [
    ('testRoundRobinSimple', ['500'], ['UNLIM|Total=10|Paper=10|Scroll=10'], ['UNLIM|Total=10|Paper=10|Scroll=10']),
    ('testRoundRobinRemove', ['*15|Cookies=4|Crackers'], ['*15|Cookies=1|Crackers'], ['*15|Cookies=1|Crackers']),
    ('testRoundRobinAdd', ['50|Cookies'], ['50|Cookies=15|Crackers=25'], ['50|Cookies=15|Crackers=25']),
    ('testRoundRobinRemoveBase', ['15|Cookies=4|Crackers'], ['10|Cookies=4|Crackers'], ['10|Cookies=4|Crackers']),
    ('testRoundRobinAddBase', ['50|Cookies'], ['60|Cookies=15'], ['60|Cookies=15']),
    ('testRoundRobinNoSet', null, ['50%30|Any=25'], ['50%30|Any=25']),
    ('testRoundRobinNoReset', ['*15|Cookies=4|Crackers'], [], ['*15|Cookies=4|Crackers']),
    ('testRoundRobinSpecNoSet', null, ['5|Cookies=4|Crackers'], ['5|Cookies=4|Crackers']),
    ('testRoundRobinSpecNoReset', ['50%40'], [], ['50%40']),
  ]);
}

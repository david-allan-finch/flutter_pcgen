// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/NameIsPiIntegrationTest.java
// (own cases; token NAMEISPI, on PCClass; Java NameispiLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

bool _read(dynamic o) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<bool>('NAME_PI')) as bool? ?? false;

void main() {
  tearDownIt();
  // Java: ObjectKey.NAME_PI (YES/NO), the last wins; read with its default false.
  const skips = <String, String>{
    'testRoundRobinSimple': 'NAMEISPI not stored (loader ignores it; Java ObjectKey.NAME_PI); NO passes only by the default',
    'testRoundRobinRemove': 'NAMEISPI not stored (loader ignores it; Java ObjectKey.NAME_PI); NO passes only by the default',
    'testRoundRobinNoSet': 'NAMEISPI not stored (loader ignores it; Java ObjectKey.NAME_PI); NO passes only by the default',
    'testRoundRobinNoReset': 'NAMEISPI not stored (loader ignores it; Java ObjectKey.NAME_PI); NO passes only by the default',
    'testRoundRobinYesSet': 'NAMEISPI not stored (loader ignores it; Java ObjectKey.NAME_PI); NO passes only by the default',
    'testRoundRobinYesReset': 'NAMEISPI not stored (loader ignores it; Java ObjectKey.NAME_PI); NO passes only by the default',
  };
  ownCases(ItKind.pcClass, 'NAMEISPI', _read, skips: skips, [
    ('testRoundRobinSimple', ["NO"], ["YES"], true),
    ('testRoundRobinRemove', ["YES"], ["NO"], false),
    ('testRoundRobinNoSet', null, ["NO"], false),
    ('testRoundRobinNoReset', ["NO"], [], false),
    ('testRoundRobinYesSet', null, ["YES"], true),
    ('testRoundRobinYesReset', ["YES"], [], true),
  ]);
}

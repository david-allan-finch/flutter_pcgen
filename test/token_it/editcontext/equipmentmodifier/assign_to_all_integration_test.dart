// FP-123 C3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/equipmentmodifier/AssignToAllIntegrationTest.java
// (6 own cases; token ASSIGNTOALL, on EquipmentModifier; Java AssigntoallToken). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines.
// See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';

import '../../token_it_support.dart';

T? _obj<T>(dynamic o, String key) => (o as dynamic).getSafeObject(CDOMObjectKey.getConstant<T>(key)) as T?;

void main() {
  tearDownIt();
  // Java: ObjectKey.ASSIGN_TO_ALL (YES true, NO false), the last wins.
  const skips = <String, String>{};
  ownCases(ItKind.eqMod, 'ASSIGNTOALL', (o) => _obj<dynamic>(o, 'ASSIGN_TO_ALL'), skips: skips, [
    ('testRoundRobinSimple', ['NO'], ['YES'], true),
    ('testRoundRobinRemove', ['YES'], ['NO'], false),
    ('testRoundRobinNoSet', null, ['NO'], false),
    ('testRoundRobinNoReset', ['NO'], [], false),
    ('testRoundRobinYesSet', null, ['YES'], true),
    ('testRoundRobinYesReset', ['YES'], [], true),
  ]);
}

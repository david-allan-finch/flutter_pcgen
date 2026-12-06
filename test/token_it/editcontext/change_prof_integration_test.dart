// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/ChangeProfIntegrationTest.java
// (own cases; token CHANGEPROF, on Ability; Java ChangeprofLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The port keeps each token text; spread as Java's ChangeProf list (prof=group).
List<String> _read(dynamic o) => [
  for (final t in _list(o, 'CHANGEPROF_LIST'))
    for (final part in t.split('|'))
      for (final src in part.split('=').first.split(',')) '$src=${part.split('=').last}',
];

void main() {
  tearDownIt();
  // Java: one ChangeProf (prof -> group) per source prof, added in order.
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'CHANGEPROF', _read, skips: skips, [
    ('testRoundRobinSimple', ["Hammer=Martial"], ["Hammer,Pipe=Martial"], ["Hammer=Martial", "Hammer=Martial", "Pipe=Martial"]),
    ('testRoundRobinRemove', ["Hammer,TYPE.Heavy=Martial"], ["Hammer=Martial|Pipe=Exotic"], ["Hammer=Martial", "TYPE.Heavy=Martial", "Hammer=Martial", "Pipe=Exotic"]),
    ('testRoundRobinNoSet', null, ["Hammer=Martial|Pipe=Exotic"], ["Hammer=Martial", "Pipe=Exotic"]),
    ('testRoundRobinNoReset', ["Hammer=Martial|Pipe=Exotic"], [], ["Hammer=Martial", "Pipe=Exotic"]),
  ]);
}

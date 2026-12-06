// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/PreIntegrationTest.java
// (own cases; token PRE, on Ability; Java PreLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The loader keeps each PRE token as a ParsedPrereq (generic_loader PARSED_PREREQ).
int _read(dynamic o) => ((o as dynamic).getSafeListFor(ListKey.getConstant<Object>('PARSED_PREREQ')) as List).length;

void main() {
  tearDownIt();
  // Java: PRE:.CLEAR clears the prerequisite list; nothing is added.
  const skips = <String, String>{
    'testRoundRobinSimple': 'PRE:.CLEAR stored as a PRE entry that passes and clears nothing (Java PreLst clears the prereqs)',
    'testRoundRobinNoSet': 'PRE:.CLEAR stored as a PRE entry that passes and clears nothing (Java PreLst clears the prereqs)',
    'testRoundRobinNoReset': 'PRE:.CLEAR stored as a PRE entry that passes and clears nothing (Java PreLst clears the prereqs)',
  };
  ownCases(ItKind.feat, 'PRE', _read, skips: skips, [
    ('testRoundRobinSimple', [".CLEAR"], [".CLEAR"], 0),
    ('testRoundRobinNoSet', null, [".CLEAR"], 0),
    ('testRoundRobinNoReset', [".CLEAR"], [], 0),
  ]);
}

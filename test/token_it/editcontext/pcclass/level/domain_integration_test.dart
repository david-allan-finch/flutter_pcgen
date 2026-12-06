// FP-123 B3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/level/DomainIntegrationTest.java
// (AbstractListIntegrationTestCase; token DOMAIN, on a class level; Java DomainToken). Java's write-back
// half of each case is N/A here (the port does not write LST); each case
// checks the runtime result of the same lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_pcgen/src/core/pc_class.dart';

import '../../../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];
/// One entry per name, with the token's PREs (a trailing |PRExxx or a
/// name[PRExxx] bracket) kept as name|PRE, as Java's list holds them.
List<String> _split(String t) {
  final parts = t.split('|');
  final pres = [for (final x in parts) if (RegExp(r'^!?PRE[A-Z]+:').hasMatch(x)) x];
  return [
    for (final x in parts)
      if (!pres.contains(x))
        x.contains('[') ? '${x.substring(0, x.indexOf('['))}|${x.substring(x.indexOf('[') + 1, x.lastIndexOf(']'))}' : [x, ...pres].join('|'),
  ];
}

void main() {
  tearDownIt();
  // Java: each domain (with its PREs) added to the level's ListKey.DOMAIN; .CLEAR removes the list.
  // The port keeps level DOMAIN texts in the class's DOMAIN_GRANTS, without the level.
  const skips = <String, String>{
    'testRoundRobinDotClear': 'level DOMAIN:.CLEAR kept as a domain, not a removal (DomainToken)',
    'testRoundRobinNoOriginalClear': 'level DOMAIN:.CLEAR kept as a domain, not a removal (DomainToken)',
    'testRoundRobinNoModClear': 'level DOMAIN:.CLEAR kept as a domain, not a removal (DomainToken)',
  };
  listFamily(ItKind.classLevel(1), 'DOMAIN', (o) => [for (final t in _list(o, 'DOMAIN_GRANTS')) ..._split(t)],
      typeLegal: false, allLegal: false, clearLegal: true, clearDotLegal: false, prereqLegal: true, skips: skips);
}

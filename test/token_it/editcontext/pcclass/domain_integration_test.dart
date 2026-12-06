// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/DomainIntegrationTest.java
// (AbstractListIntegrationTestCase; token DOMAIN, on PCClass; Java DomainToken). Java's write-back half of each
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
/// The port keeps each token text; split as Java's list: one entry per
/// name, the token's PREs kept with each name.
List<String> _split(String t) {
  final parts = t.split('|');
  final pres = [for (final x in parts) if (RegExp(r'^!?PRE[A-Z]+:').hasMatch(x)) x];
  return [for (final x in parts) if (!pres.contains(x)) [x, ...pres].join('|')];
}

void main() {
  tearDownIt();
  // Java: each domain (with its PREs) added to ListKey.DOMAIN; .CLEAR removes the list.
  const skips = <String, String>{
    'testRoundRobinDotClear': 'DOMAIN:.CLEAR kept as a domain, not a removal (DomainToken)',
    'testRoundRobinNoModClear': 'DOMAIN:.CLEAR kept as a domain, not a removal (DomainToken)',
    'testRoundRobinNoOriginalClear': 'DOMAIN:.CLEAR kept as a domain, not a removal (DomainToken)',
  };
  listFamily(ItKind.pcClass, 'DOMAIN', (o) => [for (final t in _list(o, 'DOMAIN_GRANTS')) ..._split(t)],
      typeLegal: false, allLegal: false, clearLegal: true, clearDotLegal: false, prereqLegal: true, skips: skips);
}

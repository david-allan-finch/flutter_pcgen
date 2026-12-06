// FP-123 A2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/KitIntegrationTest.java
// (AbstractListIntegrationTestCase; token KIT, on Domain). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines. See
// token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

void main() {
  tearDownIt();
  // Java KitLst: "n|kit|kit..." adds a kit choice (n of the kits) in order.
  listFamily(ItKind.domain, 'KIT', (o) => _list(o, 'KIT_LIST'), prefix: '1|',
      typeLegal: false, allLegal: true, clearLegal: false, clearDotLegal: false, prereqLegal: false,
      skips: const {});
}

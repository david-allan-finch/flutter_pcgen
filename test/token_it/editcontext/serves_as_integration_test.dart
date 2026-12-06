// FP-123 A2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/ServesAsIntegrationTest.java
// (AbstractListIntegrationTestCase; token SERVESAS, on Skill). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines. See
// token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

void main() {
  tearDownIt();
  // Java ServesAsToken: "SKILL|name|..." adds each reference in order.
  listFamily(ItKind.skill, 'SERVESAS', (o) => _list(o, 'SERVES_AS'), prefix: 'SKILL|',
      typeLegal: false, allLegal: false, clearLegal: false, clearDotLegal: false, prereqLegal: false,
      skips: const {});
}

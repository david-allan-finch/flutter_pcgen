// FP-123 A2: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/CompanionListIntegrationTest.java
// (AbstractListIntegrationTestCase + 1 own; token COMPANIONLIST, on Domain). Java's
// write-back half of each case is N/A here (the port does not write LST);
// each case checks the runtime result of the same base and .MOD lines. See
// token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

void main() {
  tearDownIt();
  // Java CompanionListLst: "Type|race|...|FOLLOWERADJUSTMENT:n" adds the
  // follower options in order; ANY is every race. No .CLEAR.
  const skips = <String, String>{};
  List<String> read(dynamic o) => _list(o, 'COMPANION_LIST');
  listFamily(ItKind.domain, 'COMPANIONLIST', read, prefix: 'Familiar|', allString: 'ANY',
      typeLegal: false, allLegal: true, clearLegal: false, clearDotLegal: false, prereqLegal: false, skips: skips);

  itCase('testRoundRobinDiffAdjustment', skips, () async {
    final o = await loadIt(ItKind.domain, 'COMPANIONLIST', ['Familiar|RACETYPE=Align|FOLLOWERADJUSTMENT:-2'],
        ['Familiar|RACETYPE=Alien|FOLLOWERADJUSTMENT:-5']);
    expect(read(o), ['Familiar|RACETYPE=Align|FOLLOWERADJUSTMENT:-2', 'Familiar|RACETYPE=Alien|FOLLOWERADJUSTMENT:-5']);
  });
}

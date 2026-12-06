// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/FollowersIntegrationTest.java
// (own cases; token FOLLOWERS, on Ability; Java FollowersLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import '../token_it_support.dart';

List<String> _list(dynamic o, String key) =>
    [for (final s in (o as dynamic).getSafeListFor(ListKey.getConstant<String>(key)) as List) '$s'];

/// The port splits each token at '|' into FOLLOWERS_LIST: read back in pairs.
List<String> _read(dynamic o) {
  final l = _list(o, 'FOLLOWERS_LIST');
  return [for (var i = 0; i + 1 < l.length; i += 2) '${l[i]}|${l[i + 1]}'];
}

void main() {
  tearDownIt();
  // Java: one FollowerLimit (type, formula) added per token.
  const skips = <String, String>{};
  ownCases(ItKind.feat, 'FOLLOWERS', _read, skips: skips, [
    ('testRoundRobinSimple', ["Follower|4+1"], ["Follower|Formula1"], ["Follower|4+1", "Follower|Formula1"]),
    ('testRoundRobinRemove', ["Follower|4+1"], ["Pet|PetForm"], ["Follower|4+1", "Pet|PetForm"]),
    ('testRoundRobinNoSet', null, ["Follower|4+1"], ["Follower|4+1"]),
    ('testRoundRobinNoReset', ["Follower|4+1"], [], ["Follower|4+1"]),
  ]);
}

// Copyright (c) 2009 Tom Parker <thpr@users.sourceforge.net>
// Copyright 2026 (C) William de'Lara
//
// This library is free software; you can redistribute it and/or modify it under
// the terms of the GNU Lesser General Public License as published by the Free
// Software Foundation; either version 2.1 of the License, or (at your option)
// any later version.
//
// This library is distributed in the hope that it will be useful, but WITHOUT
// ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
// FOR A PARTICULAR PURPOSE. See the GNU Lesser General Public License for more
// details.
//
// You should have received a copy of the GNU Lesser General Public License
// along with this library; if not, write to the Free Software Foundation, Inc.,
// 59 Temple Place, Suite 330, Boston, MA 02111-1307 USA
//
// Translation of plugin.lsttokens.editcontext.FollowersIntegrationTest

// FP-123 A3: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/FollowersIntegrationTest.java
// (own cases; token FOLLOWERS, on Ability; Java FollowersLst). Java's write-back half of
// each case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/object_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';

import 'package:flutter_pcgen/src/cdom/helper/follower_limit.dart';
import '../token_it_support.dart';


/// The port splits each token at '|' into FOLLOWERS_LIST: read back in pairs.
// FP-136 merge: the companions block (FP-63 N5) stores FOLLOWERS as Java's
// FollowerLimit (a CompanionList reference and a formula) on ListKey FOLLOWERS.
List<String> _read(dynamic o) => [
      for (final fl in (o as dynamic).getSafeListFor(ListKey.getConstant<FollowerLimit>('FOLLOWERS')) as List)
        '${(fl as FollowerLimit).getCompanionList().getName()}|${fl.getValue()}'
    ];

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

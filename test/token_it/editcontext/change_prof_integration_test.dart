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
// Translation of plugin.lsttokens.editcontext.ChangeProfIntegrationTest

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
// FP-167a: the loader keeps one `source=Type` per source (CHANGE_PROF).
List<String> _read(dynamic o) => _list(o, 'CHANGE_PROF');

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

// Copyright (c) 2007 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of plugin.lsttokens.editcontext.pcclass.SkillListIntegrationTest

// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/SkillListIntegrationTest.java
// (AbstractListIntegrationTestCase; token SKILLLIST, on PCClass; Java SkilllistToken). Java's write-back half of each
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

void main() {
  tearDownIt();
  // Java: ObjectKey.SKILLLIST_CHOICE: "n|list|list" is one choice, put, so the last token wins (isMerge false).
  // The port keeps the last token's text (SKILLLIST_CHOICE_TEXT, FP-143 part 3).
  const skips = <String, String>{
  };
  listFamily(ItKind.pcClass, 'SKILLLIST',
      (o) => [if ((o as dynamic).getObject(CDOMObjectKey.getConstant<String>('SKILLLIST_CHOICE_TEXT')) case final String v) v],
      prefix: '1|', merge: false, overwrite: true,
      typeLegal: false, allLegal: true, clearLegal: false, clearDotLegal: false, prereqLegal: false, skips: skips);
}

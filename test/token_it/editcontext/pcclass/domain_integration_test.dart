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
// Translation of plugin.lsttokens.editcontext.pcclass.DomainIntegrationTest

// FP-123 B1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/pcclass/DomainIntegrationTest.java
// (AbstractListIntegrationTestCase; token DOMAIN, on PCClass; Java DomainToken). Java's write-back half of each
// case is N/A here (the port does not write LST); each case checks the
// runtime result of the same base and .MOD lines. See token_it_support.dart.
// ignore_for_file: unused_import, unused_element
import 'package:flutter_pcgen/src/core/qualified_domain.dart';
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
  const skips = <String, String>{}; // FP-146: all pass
  listFamily(ItKind.pcClass, 'DOMAIN', (o) => [for (final d in (o as dynamic).getSafeListFor(classDomainsKey) as List) (d as QualifiedDomain).text], // FP-146
      typeLegal: false, allLegal: false, clearLegal: true, clearDotLegal: false, prereqLegal: true, skips: skips);
}

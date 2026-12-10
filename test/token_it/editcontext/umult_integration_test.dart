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
// Translation of plugin.lsttokens.editcontext.UmultIntegrationTest

// FP-123 A1: the Dart counterpart of pcgen-java
// code/src/itest/plugin/lsttokens/editcontext/UmultIntegrationTest.java
// (AbstractIntegerIntegrationTestCase; token UMULT, on Ability). Java's write-back half of each case is
// N/A here (the port does not write LST); each case checks the runtime
// result of the same base and .MOD lines. See token_it_support.dart.
import 'package:flutter_pcgen/src/cdom/enumeration/integer_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/list_key.dart';
import 'package:flutter_pcgen/src/cdom/enumeration/string_key.dart';
import 'package:flutter_test/flutter_test.dart';

import '../token_it_support.dart';

// ignore_for_file: unused_import

/// Java IntegerKey.UMULT: one number (FP-143: the port stores it so too).
int? _read(dynamic o) => (o as dynamic).getInt(IntegerKey.umult) as int?;

void main() {
  tearDownIt();
  // Java UmultLst: AbstractIntToken (positive, overwrite), .CLEAR removes.
  integerFamily(ItKind.feat, 'UMULT', _read,
      zero: false, negative: false, positive: true, overwrite: true, clear: true);
}

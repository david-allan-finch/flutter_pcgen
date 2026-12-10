// Copyright 2014-20 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.formula.base.VariableLibrary

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/exception/legal_variable_exception.dart';
import 'package:flutter_pcgen/src/formula/base/implemented_scope.dart';
import 'package:flutter_pcgen/src/formula/base/scope_instance.dart';
import 'package:flutter_pcgen/src/formula/base/variable_id.dart';

abstract interface class VariableLibrary {
  void assertLegalVariableID(String varName, ImplementedScope scope,
      FormatManager<dynamic> formatManager);

  bool isLegalVariableID(ImplementedScope scope, String varName);

  FormatManager<dynamic>? getVariableFormat(ImplementedScope scope, String varName);

  VariableID<dynamic> getVariableID(ScopeInstance scopeInst, String varName);

  List<FormatManager<dynamic>> getInvalidFormats();

  T getDefault<T>(FormatManager<T> formatManager);
}

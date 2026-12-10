// Copyright 2014 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.formula.base.VariableID

import 'package:flutter_pcgen/src/base/lang/case_insensitive_string.dart';
import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/base/scope_instance.dart';

class VariableID<T> {
  final FormatManager<T> formatManager;
  final ScopeInstance scope;
  final CaseInsensitiveString _varName;

  VariableID(ScopeInstance scopeInst, FormatManager<T> formatManager, String varName)
      : scope = scopeInst,
        formatManager = formatManager,
        _varName = CaseInsensitiveString(varName) {
    checkLegalVarName(varName);
  }

  String getName() => _varName.toString();

  ScopeInstance getScope() => scope;

  FormatManager<T> getFormatManager() => formatManager;

  @override
  int get hashCode {
    const prime = 31;
    int result = prime + _varName.hashCode;
    result = (prime * result) + scope.hashCode;
    return result;
  }

  @override
  bool operator ==(Object obj) {
    if (obj is VariableID) {
      return _varName == obj._varName &&
          formatManager == obj.formatManager &&
          scope == obj.scope;
    }
    return false;
  }

  @override
  String toString() =>
      '${scope.getImplementedScope().getName()} Variable: $_varName (${formatManager.getIdentifierType()})';

  static void checkLegalVarName(String varName) {
    if (varName.isEmpty) {
      throw ArgumentError('Variable Name cannot be empty');
    }
    if (varName != varName.trim()) {
      throw ArgumentError('Variable Name cannot start/end with whitespace');
    }
  }
}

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
// Translation of pcgen.base.formula.inst.VariableManager

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/base/implemented_scope.dart';
import 'package:flutter_pcgen/src/formula/base/scope_instance.dart';
import 'package:flutter_pcgen/src/formula/base/variable_id.dart';
import 'package:flutter_pcgen/src/formula/base/variable_library.dart';
import 'package:flutter_pcgen/src/formula/exception/legal_variable_exception.dart';

class VariableManager implements VariableLibrary {
  // Maps variable name (lowercase) to its defining scope and format
  final Map<String, Map<ImplementedScope, FormatManager<dynamic>>> _variables = {};

  @override
  void assertLegalVariableID(String varName, ImplementedScope scope,
      FormatManager<dynamic> formatManager) {
    VariableID.checkLegalVarName(varName);
    final lowerName = varName.toLowerCase();
    final scopeMap = _variables.putIfAbsent(lowerName, () => {});

    if (scopeMap.containsKey(scope)) {
      final existing = scopeMap[scope]!;
      if (existing.getIdentifierType() != formatManager.getIdentifierType()) {
        throw LegalVariableException(
            'Variable $varName already defined in scope ${scope.getName()} '
            'with different format: ${existing.getIdentifierType()}');
      }
    } else {
      // Check for conflicting scopes
      for (final existingScope in scopeMap.keys) {
        if (_scopesConflict(scope, existingScope)) {
          throw LegalVariableException(
              'Variable $varName conflicts between scopes '
              '${scope.getName()} and ${existingScope.getName()}');
        }
      }
      scopeMap[scope] = formatManager;
    }
  }

  bool _scopesConflict(ImplementedScope a, ImplementedScope b) {
    if (a == b) return true;
    if (a.drawsFrom().contains(b)) return true;
    if (b.drawsFrom().contains(a)) return true;
    return false;
  }

  @override
  bool isLegalVariableID(ImplementedScope scope, String varName) {
    final scopeMap = _variables[varName.toLowerCase()];
    if (scopeMap == null) return false;
    if (scopeMap.containsKey(scope)) return true;
    for (final drawFrom in scope.drawsFrom()) {
      if (scopeMap.containsKey(drawFrom)) return true;
    }
    return false;
  }

  @override
  FormatManager<dynamic>? getVariableFormat(ImplementedScope scope, String varName) {
    final scopeMap = _variables[varName.toLowerCase()];
    if (scopeMap == null) return null;
    if (scopeMap.containsKey(scope)) return scopeMap[scope];
    for (final drawFrom in scope.drawsFrom()) {
      if (scopeMap.containsKey(drawFrom)) return scopeMap[drawFrom];
    }
    return null;
  }

  @override
  VariableID<dynamic> getVariableID(ScopeInstance scopeInst, String varName) {
    final scope = scopeInst.getImplementedScope();
    final format = getVariableFormat(scope, varName);
    if (format == null) {
      throw ArgumentError(
          'Variable $varName is not legal in scope ${scope.getName()}');
    }
    return VariableID(scopeInst, format, varName);
  }

  @override
  List<FormatManager<dynamic>> getInvalidFormats() => [];

  @override
  T getDefault<T>(FormatManager<T> formatManager) {
    throw UnimplementedError('getDefault not implemented in VariableManager');
  }
}

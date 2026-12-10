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
// Translation of pcgen.base.solver.SimpleSolverManager

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/base/evaluation_manager.dart';
import 'package:flutter_pcgen/src/formula/base/variable_id.dart';
import 'package:flutter_pcgen/src/formula/solver/modifier.dart';
import 'package:flutter_pcgen/src/formula/solver/process_step.dart';
import 'package:flutter_pcgen/src/formula/solver/solver.dart';
import 'package:flutter_pcgen/src/formula/solver/solver_manager.dart';

class SimpleSolverManager implements SolverManager {
  final Map<VariableID<dynamic>, Solver<dynamic>> _solvers = {};
  final Map<VariableID<dynamic>, dynamic> _defaults;

  SimpleSolverManager(this._defaults);

  Solver<T> _getSolver<T>(VariableID<T> varID) {
    return _solvers.putIfAbsent(varID, () {
      final defaultVal = _defaults[varID] as T? ?? varID.getFormatManager().initializeFrom(_EmptyValueStore());
      return Solver<T>(varID.getFormatManager(), defaultVal as T);
    }) as Solver<T>;
  }

  @override
  void addModifier<T>(VariableID<T> varID, Modifier<T> modifier, Object source) {
    _getSolver(varID).addModifier(modifier, source);
  }

  @override
  bool removeModifier<T>(VariableID<T> varID, Modifier<T> modifier, Object source) {
    return _getSolver(varID).removeModifier(modifier, source);
  }

  @override
  T solve<T>(VariableID<T> varID, EvaluationManager manager) {
    return _getSolver(varID).process(manager);
  }

  @override
  List<ProcessStep<dynamic>> diagnose(VariableID<dynamic> varID, EvaluationManager manager) {
    return _getSolver(varID).diagnose(manager);
  }
}

class _EmptyValueStore {
  Object? getValueFor(String identifier) => null;
}

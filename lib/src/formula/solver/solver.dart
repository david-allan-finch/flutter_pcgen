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
// Translation of pcgen.base.solver.Solver

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/base/evaluation_manager.dart';
import 'package:flutter_pcgen/src/formula/solver/modifier.dart';
import 'package:flutter_pcgen/src/formula/solver/process_step.dart';

class Solver<T> {
  final FormatManager<T> _formatManager;
  final T _defaultValue;
  final List<Modifier<T>> _modifiers = [];

  Solver(this._formatManager, this._defaultValue);

  void addModifier(Modifier<T> modifier, Object source) {
    _modifiers.add(modifier);
    _modifiers.sort((a, b) => a.getPriority().compareTo(b.getPriority()));
  }

  bool removeModifier(Modifier<T> modifier, Object source) {
    return _modifiers.remove(modifier);
  }

  T process(EvaluationManager manager) {
    T result = _defaultValue;
    for (final modifier in _modifiers) {
      result = modifier.process(result, manager);
    }
    return result;
  }

  List<ProcessStep<T>> diagnose(EvaluationManager manager) {
    final steps = <ProcessStep<T>>[];
    T result = _defaultValue;
    for (final modifier in _modifiers) {
      final previous = result;
      result = modifier.process(result, manager);
      steps.add(ProcessStep(modifier, previous, result));
    }
    return steps;
  }

  FormatManager<T> getFormatManager() => _formatManager;

  bool isEmpty() => _modifiers.isEmpty;
}

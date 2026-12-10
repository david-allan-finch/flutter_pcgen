// Copyright 2014-15 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.formula.inst.ComplexNEPFormula

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/base/evaluation_manager.dart';
import 'package:flutter_pcgen/src/formula/parse/node.dart';
import 'package:flutter_pcgen/src/formula/visitor/evaluate_visitor.dart';
import 'package:flutter_pcgen/src/formula/visitor/static_visitor.dart';
import 'package:flutter_pcgen/src/formula/inst/nep_formula.dart';

// A full formula parsed from a string expression.
class ComplexNEPFormula<T> implements NEPFormula<T> {
  final String _expression;
  final FormatManager<T> _formatManager;
  final Node _rootNode;
  final EvaluateVisitor _evaluateVisitor;
  final StaticVisitor _staticVisitor;

  ComplexNEPFormula(
    this._expression,
    this._formatManager,
    this._rootNode,
    this._evaluateVisitor,
    this._staticVisitor,
  );

  @override
  T evaluate(EvaluationManager manager) {
    return _evaluateVisitor.visit(_rootNode, manager) as T;
  }

  @override
  FormatManager<T> getFormatManager() => _formatManager;

  @override
  bool isStatic() => _staticVisitor.visit(_rootNode, null);

  @override
  String toExpression() => _expression;

  @override
  String toString() => 'Formula($_expression)';
}

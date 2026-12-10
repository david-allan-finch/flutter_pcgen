// Copyright 2014-16 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.base.formula.inst.SimpleOperatorLibrary

import 'package:flutter_pcgen/src/base/util/format_manager.dart';
import 'package:flutter_pcgen/src/formula/base/operator_action.dart';
import 'package:flutter_pcgen/src/formula/base/operator_library.dart';
import 'package:flutter_pcgen/src/formula/base/unary_action.dart';
import 'package:flutter_pcgen/src/formula/parse/operator.dart';

class SimpleOperatorLibrary implements OperatorLibrary {
  final List<OperatorAction> _binaryActions = [];
  final List<UnaryAction> _unaryActions = [];

  @override
  void addAction(OperatorAction action) => _binaryActions.add(action);

  @override
  void addUnaryAction(UnaryAction action) => _unaryActions.add(action);

  @override
  Object evaluate(Operator operator, Object left, Object right,
      FormatManager<dynamic>? asserted) {
    for (final action in _binaryActions) {
      if (action.getOperator() == operator) {
        final result = action.processAbstract(left.runtimeType, right.runtimeType, asserted);
        if (result != null) {
          return action.evaluate(left, right, asserted);
        }
      }
    }
    throw StateError('No OperatorAction found for $operator on ${left.runtimeType}, ${right.runtimeType}');
  }

  @override
  FormatManager<dynamic>? processAbstract(Operator operator, Type format1,
      Type format2, FormatManager<dynamic>? asserted) {
    for (final action in _binaryActions) {
      if (action.getOperator() == operator) {
        final result = action.processAbstract(format1, format2, asserted);
        if (result != null) return result;
      }
    }
    return null;
  }

  @override
  Object evaluateUnary(Operator operator, Object argument) {
    for (final action in _unaryActions) {
      if (action.getOperator() == operator) {
        final result = action.processAbstract(argument.runtimeType);
        if (result != null) {
          return action.evaluate(argument);
        }
      }
    }
    throw StateError('No UnaryAction found for $operator on ${argument.runtimeType}');
  }

  @override
  FormatManager<dynamic>? processAbstractUnary(Operator operator, Type format) {
    for (final action in _unaryActions) {
      if (action.getOperator() == operator) {
        final result = action.processAbstract(format);
        if (result != null) return result;
      }
    }
    return null;
  }
}

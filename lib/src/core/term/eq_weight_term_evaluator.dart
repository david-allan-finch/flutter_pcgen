// Copyright (c) 2008 Andrew Wilson <nuance@users.sourceforge.net>.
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
// Translation of pcgen.core.term.EQWeightTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_eq_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

/// Returns the weight (in pounds) of an Equipment item, with special handling
/// for ammunition during cost calculation to avoid double-counting.
class EQWeightTermEvaluator extends BaseEQTermEvaluator implements TermEvaluator {
  EQWeightTermEvaluator(String expressionString) {
    originalText = expressionString;
  }

  @override
  String evaluate(dynamic eq) {
    if (eq.isCalculatingCost() && eq.isWeightAlreadyUsed()) {
      return '0';
    }
    final weight = eq.getWeightInPounds();
    if (eq.isCalculatingCost() && eq.isAmmunition()) {
      final unitWeight =
          (weight as num).toDouble() / eq.getSafeInt(IntegerKey.baseQuantity);
      eq.setWeightAlreadyUsed(true);
      return unitWeight.toString();
    }
    eq.setWeightAlreadyUsed(true);
    return weight.toString();
  }

  @override
  bool isSourceDependant() => true;

  bool isStatic() => false;
}

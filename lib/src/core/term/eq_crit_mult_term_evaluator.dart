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
// Translation of pcgen.core.term.EQCritMultTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_eq_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class EQCritMultTermEvaluator extends BaseEQTermEvaluator implements TermEvaluator {
  EQCritMultTermEvaluator(String expressionString) {
    originalText = expressionString;
  }

  @override
  double? resolveForEquipment(dynamic eq, bool primary, dynamic pc) {
    // Deprecated when CRITMULT control is used
    if (primary) {
      return (eq.getCritMultiplier() as num).toDouble();
    }
    return (eq.getAltCritMultiplier() as num).toDouble();
  }

  @override
  String evaluateForEquipment(dynamic eq, bool primary, dynamic pc) {
    // Returns multiplier as string (e.g. "x2")
    if (primary) {
      return 'x${(eq.getCritMultiplier() as num).toInt()}';
    }
    return 'x${(eq.getAltCritMultiplier() as num).toInt()}';
  }

  @override
  bool isSourceDependant() => false;
}

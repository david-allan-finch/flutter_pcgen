// Copyright 2003 (C) Chris Ward <frugal@purplewombat.co.uk>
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
// Translation of pcgen.core.prereq.PrerequisiteOperator

import 'package:flutter_pcgen/src/core/prereq/prerequisite_exception.dart';

/// Comparison operator for prerequisites.
enum PrerequisiteOperator {
  gteq('>='),
  gt('>'),
  eq('='),
  neq('!='),
  lt('<'),
  lteq('<=');

  final String formulaSyntax;

  const PrerequisiteOperator(this.formulaSyntax);

  PrerequisiteOperator invert() {
    switch (this) {
      case PrerequisiteOperator.gteq:
        return PrerequisiteOperator.lt;
      case PrerequisiteOperator.gt:
        return PrerequisiteOperator.lteq;
      case PrerequisiteOperator.eq:
        return PrerequisiteOperator.neq;
      case PrerequisiteOperator.neq:
        return PrerequisiteOperator.eq;
      case PrerequisiteOperator.lt:
        return PrerequisiteOperator.gteq;
      case PrerequisiteOperator.lteq:
        return PrerequisiteOperator.gt;
    }
  }

  bool booleanCompare(double a, double b) {
    switch (this) {
      case PrerequisiteOperator.gteq:
        return a >= b;
      case PrerequisiteOperator.gt:
        return a > b;
      case PrerequisiteOperator.eq:
        return (a - b).abs() < 1e-10;
      case PrerequisiteOperator.neq:
        return (a - b).abs() >= 1e-10;
      case PrerequisiteOperator.lt:
        return a < b;
      case PrerequisiteOperator.lteq:
        return a <= b;
    }
  }

  int compareInt(int leftHandOp, int rightHandOp) {
    return compareDouble(leftHandOp.toDouble(), rightHandOp.toDouble()).toInt();
  }

  double compareDouble(double leftHandOp, double rightHandOp) {
    if (booleanCompare(leftHandOp, rightHandOp)) {
      if (leftHandOp < 0.0 || leftHandOp == 0.0) return 1;
      return leftHandOp;
    }
    return 0;
  }

  static PrerequisiteOperator getOperatorByName(String operatorName) {
    final upper = operatorName.toUpperCase();
    for (final op in PrerequisiteOperator.values) {
      if (op.name.toUpperCase() == upper) return op;
    }
    for (final op in PrerequisiteOperator.values) {
      if (op.formulaSyntax == operatorName) return op;
    }
    throw PrerequisiteException('Invalid operator: $operatorName');
  }
}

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
// Translation of pcgen.core.term.PCEqTypeTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_util.dart';

class PCEqTypeTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  static final RegExp _fpRegex = RegExp(
      r'^[\x00-\x20]*[+-]?(NaN|Infinity|((\d+(\.)?\d*([eE][+-]?\d+)?)|(\.\d+([eE][+-]?\d+)?)|(((0[xX][0-9a-fA-F]+(\.)?)|(0[xX][0-9a-fA-F]*(\.)[0-9a-fA-F]+))[pP][+-]?\d+))[fFdD]?)[\x00-\x20]*$');

  PCEqTypeTermEvaluator(String originalText) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    final sTok = evaluate(pc);
    if (_fpRegex.hasMatch(sTok)) {
      return TermUtil.convertToFloat(originalText, sTok);
    }
    return 0.0;
  }

  @override
  String evaluate(dynamic pc) {
    // TODO: Requires EqTypeToken.getToken(originalText, pc, null).
    // Returns originalText as a stub.
    return originalText;
  }

  @override
  bool isSourceDependant() => false;
}

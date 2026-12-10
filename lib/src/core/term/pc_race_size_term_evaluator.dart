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
// Translation of pcgen.core.term.PCRaceSizeTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCRaceSizeTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  PCRaceSizeTermEvaluator(String originalText) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    // Returns the safe value of FormulaKey.SIZE resolved for the race.
    // TODO: Requires formula resolution infrastructure.
    // Stub: returns the numeric size of the race if available.
    try {
      return (pc.getDisplay().getRace().getSafeObject(CDOMObjectKey.getConstant('SIZE')).resolve(pc, '') as num)
          .toDouble();
    } catch (_) {
      return 0.0;
    }
  }

  @override
  bool isSourceDependant() => false;
}

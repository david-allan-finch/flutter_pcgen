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
// Translation of pcgen.core.term.PCSPellBaseStatScoreEvaluatorTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCSPellBaseStatScoreEvaluatorTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final String classKey;

  PCSPellBaseStatScoreEvaluatorTermEvaluator(String originalText, this.classKey) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    final aClass = pc.getClassKeyed(classKey);
    if (aClass == null) return 0.0;
    // TODO: Requires CDOMObjectKey.SPELL_STAT and CDOMSingleRef for PCStat lookup.
    // Stub: attempts to get stat mod directly from display.
    final ss = aClass.getSpellStat();
    if (ss == null) return 10.0;
    return (pc.getDisplay().getStatModFor(ss) as num? ?? 0).toDouble();
  }

  @override
  bool isSourceDependant() => true;
}

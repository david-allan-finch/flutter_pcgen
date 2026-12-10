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
// Translation of pcgen.core.term.PCBonusLangTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCBonusLangTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  PCBonusLangTermEvaluator(String originalText) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    // TODO: Requires Globals.checkRule(RuleConstants.INTBONUSLANG).
    // Partial implementation: computes count - currentLangCount without the
    // INTBONUSLANG rule check.
    final display = pc.getDisplay();
    final nml = (display.totalNonMonsterLevels() as num).toInt();
    final hd = (display.totalHitDice() as num).toInt();
    if ((nml > 1) || (nml > 0 && hd > 0)) {
      // TODO: check Globals.checkRule(RuleConstants.INTBONUSLANG)
      // For now, skip the bonus lang in this case (conservative stub).
      return 0.0;
    }
    final count = (pc.getBonusLanguageCount() as num).toInt();
    final a = pc.getBonusLanguageAbility();
    final currentLangCount = (pc.getDetailedAssociationCount(a) as num).toInt();
    return (count - currentLangCount).toDouble();
  }

  @override
  bool isSourceDependant() => false;
}

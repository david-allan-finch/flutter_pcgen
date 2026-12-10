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
// Translation of pcgen.core.term.PCCasterLevelTotalTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCasterLevelTotalTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  PCCasterLevelTotalTermEvaluator(String originalText) {
    this.originalText = originalText;
  }

  /// If no spell is given, totals caster level across all spell classes.
  @override
  double? resolve(dynamic pc) => resolveWithSpell(pc, null);

  @override
  double? resolveWithSpell(dynamic pc, dynamic aSpell) {
    int iLev = 0;
    for (final pcClass in pc.getDisplay().getClassSet()) {
      if ((pcClass.getSpellType() as String).toUpperCase() != 'NONE') {
        final classKey = pcClass.getKeyName() as String;
        final pcBonus = (pc.getTotalBonusTo('PCLEVEL', classKey) as num).toInt();
        final castBonus = (pc.getTotalBonusTo('CASTERLEVEL', classKey) as num).toInt();
        final iClass = (castBonus == 0) ? (pc.getDisplay().getLevel(pcClass) as num).toInt() : 0;
        final spellType = pcClass.getSpellType() as String;
        iLev += (pc.getTotalCasterLevelWithSpellBonus(
                aSpell, (aSpell == null) ? null : aSpell.getSpell(),
                spellType, classKey, iClass + pcBonus) as num)
            .toInt();
      }
    }
    return iLev.toDouble();
  }

  @override
  bool isSourceDependant() => false;
}

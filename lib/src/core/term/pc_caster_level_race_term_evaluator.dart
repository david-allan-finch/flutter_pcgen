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
// Translation of pcgen.core.term.PCCasterLevelRaceTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCasterLevelRaceTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final String source;

  PCCasterLevelRaceTermEvaluator(String originalText, String src)
      : source = 'RACE.$src' {
    this.originalText = originalText;
  }

  /// Makes no sense without a spell.
  @override
  double? resolve(dynamic pc) => 0.0;

  @override
  double? resolveWithSpell(dynamic pc, dynamic aSpell) {
    if (aSpell == null) return 0.0;
    final lev = (pc.getTotalCasterLevelWithSpellBonus(
            aSpell, aSpell.getSpell(), 'NONE', source, 0) as num)
        .toDouble();
    return lev < 0.0 ? 0.0 : lev;
  }

  @override
  bool isSourceDependant() => true;
}

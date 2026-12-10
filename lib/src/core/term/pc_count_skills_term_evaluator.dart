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
// Translation of pcgen.core.term.PCCountSkillsTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCountSkillsTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final String filterToken;

  PCCountSkillsTermEvaluator(String originalText, this.filterToken) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    int count = 0;
    // TODO: Requires SkillFilter.getByToken and pc.getSkillFilter().
    // Uses VISIBLE_EXPORT view as per Java code (noted as potential bug in Java too).
    final skills = pc.getDisplay().getPartialSkillList('VISIBLE_EXPORT');
    for (final sk in skills) {
      if (pc.includeSkill(sk, filterToken) == true && sk.qualifies(pc, null) == true) {
        count++;
      }
    }
    return count.toDouble();
  }

  @override
  bool isSourceDependant() => false;
}

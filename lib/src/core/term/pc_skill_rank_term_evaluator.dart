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
// Translation of pcgen.core.term.PCSkillRankTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pcd_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_util.dart';

class PCSkillRankTermEvaluator extends BasePCDTermEvaluator implements TermEvaluator {
  final String rank;

  PCSkillRankTermEvaluator(String originalText, this.rank) {
    this.originalText = originalText;
  }

  @override
  double? resolveDisplay(dynamic display) {
    return TermUtil.convertToFloat(originalText, evaluateDisplay(display));
  }

  @override
  String evaluateDisplay(dynamic display) {
    // TODO: Requires Globals.getContext().getReferenceContext() for Skill lookup.
    // Stub: looks up skill by key name directly.
    final skill = display.getSkillKeyed(rank);
    if (skill == null || display.hasSkill(skill) != true) {
      return '0.0';
    }
    return display.getRank(skill).toString();
  }

  @override
  bool isSourceDependant() => false;
}

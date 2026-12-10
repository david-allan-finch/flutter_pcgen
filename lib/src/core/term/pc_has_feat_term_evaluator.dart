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
// Translation of pcgen.core.term.PCHasFeatTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCHasFeatTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final String feat;

  PCHasFeatTermEvaluator(String originalText, this.feat) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    // Uses FEAT category and checks both full name and name without choices.
    // TODO: Requires AbilityCategory.FEAT and AbilityUtilities.removeChoicesFromName.
    // Partial implementation using pc.hasAbilityKeyed directly.
    final hasFeat = pc.hasAbilityKeyed('FEAT', feat) == true;
    return hasFeat ? 1.0 : 0.0;
  }

  @override
  bool isSourceDependant() => false;
}

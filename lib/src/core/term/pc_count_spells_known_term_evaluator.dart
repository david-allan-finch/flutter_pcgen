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
// Translation of pcgen.core.term.PCCountSpellsKnownTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCountSpellsKnownTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final List<int> nums;

  PCCountSpellsKnownTermEvaluator(String originalText, this.nums) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    // TODO: Requires SettingsHandler.getPrintSpellsWithPC() and
    // Globals.getDefaultSpellBook(). Stub: sums character spell counts.
    double count = 0.0;
    if (nums[0] == -1) {
      for (final pcClass in pc.getDisplay().getClassSet()) {
        count += (pc.getCharacterSpellCount(pcClass) as num).toDouble();
      }
    } else {
      final pObj = pc.getSpellClassAtIndex(nums[0]);
      if (pObj != null) {
        // TODO: Requires Globals.getDefaultSpellBook()
        count = (pc.getCharacterSpells(pObj, null, '', nums[1]).length as num).toDouble();
      }
    }
    return count;
  }

  @override
  bool isSourceDependant() => false;
}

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
// Translation of pcgen.core.term.PCCountSpellsLevelsInBookTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCountSpellsLevelsInBookTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final int classNum;
  final int sbookNum;

  PCCountSpellsLevelsInBookTermEvaluator(String originalText, List<int> nums)
      : classNum = nums[0],
        sbookNum = nums[1] {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    // TODO: Requires Globals.getDefaultSpellBook().
    String bookName = '';
    if (sbookNum > 0) {
      bookName = pc.getDisplay().getSpellBookNames()[sbookNum] as String;
    }

    final pObj = pc.getSpellClassAtIndex(classNum);
    if (pObj != null) {
      for (int levelNum = 0; levelNum >= 0; ++levelNum) {
        final aList = pc.getCharacterSpells(pObj, null, bookName, levelNum);
        if ((aList as List).isEmpty) {
          return levelNum.toDouble();
        }
      }
    }
    return 0.0;
  }

  @override
  bool isSourceDependant() => false;
}

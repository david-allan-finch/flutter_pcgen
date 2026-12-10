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
// Translation of pcgen.core.term.PCCountSpellTimesTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCountSpellTimesTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final int classNum;
  final int bookNum;
  final int spellLevel;
  final int spellNumber;

  PCCountSpellTimesTermEvaluator(String originalText, List<int> fields)
      : classNum = fields[0],
        bookNum = fields[1],
        spellLevel = (fields[0] == -1) ? -1 : fields[2],
        spellNumber = fields[3] {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    // TODO: Requires Globals.getDefaultSpellBook().
    String bookName;
    if (classNum == -1) {
      bookName = '';
    } else if (bookNum > 0) {
      bookName = pc.getDisplay().getSpellBookNames()[bookNum] as String;
    } else {
      bookName = '';
    }

    if (bookName.isNotEmpty || classNum == -1) {
      List<dynamic> csList = [];

      if (classNum == -1) {
        for (final cl in pc.getDisplay().getClassSet()) {
          for (final cs in pc.getCharacterSpells(cl, bookName)) {
            if (!csList.contains(cs)) {
              csList.add(cs);
            }
          }
        }
        csList.sort();
      } else {
        final pcClass = pc.getSpellClassAtIndex(classNum);
        if (pcClass != null) {
          csList = List.from(pc.getCharacterSpells(pcClass, null, bookName, spellLevel));
        }
      }

      if (spellNumber < csList.length) {
        final cs = csList[spellNumber];
        final si = cs.getSpellInfoFor(bookName, spellLevel);
        if (si != null) {
          return (si.getTimes() as num).toDouble();
        }
      }
    }

    return 0.0;
  }

  @override
  bool isSourceDependant() => false;
}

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
// Translation of pcgen.core.term.PCModEquipTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCModEquipTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final String modEq;

  PCModEquipTermEvaluator(String originalText, this.modEq) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    return _process(pc).toDouble();
  }

  int _process(dynamic pc) {
    if (modEq == 'AC') {
      return (pc.modToACFromEquipment() as num).toInt();
    }
    if (modEq == 'ACCHECK') {
      return (pc.processOldAcCheck() as num).toInt();
    }
    if (modEq == 'MAXDEX') {
      return (pc.processOldMaxDex() as num).toInt();
    }
    if (modEq == 'SPELLFAILURE') {
      // TODO: Requires EqToken.getSpellFailureTokenInt for each equipped item.
      int bonus = 0;
      for (final eq in pc.getEquippedEquipmentSet()) {
        bonus += (eq.getSpellFailure(pc) as num? ?? 0).toInt();
      }
      bonus += (pc.getTotalBonusTo('MISC', 'SPELLFAILURE') as num).toInt();
      return bonus;
    }
    return 0;
  }

  @override
  bool isSourceDependant() => false;
}

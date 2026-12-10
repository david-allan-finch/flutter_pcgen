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
// Translation of pcgen.core.term.PCSizeIntEQTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCSizeIntEQTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final String source;

  PCSizeIntEQTermEvaluator(String expressionString, this.source) {
    originalText = expressionString;
  }

  @override
  double? resolve(dynamic pc) {
    int modSize = 0;
    final eq = pc.getEquipmentNamed(source);
    if (eq != null) {
      // Check weapon prof bonus
      final ref = eq.getWeaponProf();
      if (ref != null) {
        final profName = ref.getKeyName() as String;
        modSize = (pc.getTotalBonusTo('WEAPONPROF=$profName', 'PCSIZE') as num).toInt();
      }
      // Check each equipment type
      for (final eqType in eq.typeList()) {
        final i = (pc.getTotalBonusTo('WEAPONPROF=TYPE.$eqType', 'PCSIZE') as num).toInt();
        if (modSize < i) {
          modSize = i;
        }
      }
    }
    return ((pc.sizeInt() as num).toInt() + modSize).toDouble();
  }

  @override
  bool isSourceDependant() => true;
}

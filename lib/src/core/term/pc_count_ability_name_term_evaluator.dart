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
// Translation of pcgen.core.term.PCCountAbilityNameTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_count_abilities_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCountAbilityNameTermEvaluator extends BasePCCountAbilitiesTermEvaluator
    implements TermEvaluator {
  final String key;
  // visible and hidden override the base class fields for this evaluator
  final bool _visible;
  final bool _hidden;

  PCCountAbilityNameTermEvaluator(
      String originalText, dynamic abCat, this.key, this._visible, this._hidden) {
    this.originalText = originalText;
    this.abCat = abCat;
    visible = _visible;
    hidden = _hidden;
  }

  @override
  double? resolve(dynamic pc) {
    double count = 0.0;
    final abilityList = getAbilities(pc);
    for (final anAbility in abilityList) {
      if ((anAbility.getAbilityKey() as String).toLowerCase() == key.toLowerCase()) {
        count += countVisibleAbility(pc, anAbility, _visible, _hidden, false);
        break;
      }
    }
    return count;
  }

  @override
  List<dynamic> getAbilities(dynamic pc) {
    return List.from(pc.getCNAbilities(abCat));
  }

  @override
  bool isSourceDependant() => false;
}

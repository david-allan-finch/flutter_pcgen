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
// Translation of pcgen.core.term.PCCountSpellRaceTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCountSpellRaceTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  PCCountSpellRaceTermEvaluator(String originalText) {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    // Returns 1.0 if the first spell class object is a Race, 0.0 otherwise.
    // TODO: Requires isinstance check against Race type — using duck-typing as proxy.
    final aSpellRace = pc.getSpellClassAtIndex(0);
    try {
      // If the object has a getRace method or identifies as Race, return 1.0.
      // As a stub, check if it responds to isRace() or has runtimeType name "Race".
      if (aSpellRace != null && aSpellRace.runtimeType.toString().contains('Race')) {
        return 1.0;
      }
    } catch (_) {}
    return 0.0;
  }

  @override
  bool isSourceDependant() => false;
}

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
// Translation of pcgen.core.term.BasePCDTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_util.dart';

/// Abstract base for term evaluators that delegate to a CharacterDisplay
/// rather than directly to PlayerCharacter.
abstract class BasePCDTermEvaluator extends BasePCTermEvaluator {
  @override
  String evaluate(dynamic pc) => evaluateDisplay(pc.getDisplay());

  String evaluateDisplay(dynamic display) {
    final r = resolveDisplay(display);
    return r == null ? '0' : r.toInt().toString();
  }

  @override
  String evaluateWithSpell(dynamic pc, dynamic aSpell) =>
      evaluateDisplayWithSpell(pc.getDisplay(), aSpell);

  String evaluateDisplayWithSpell(dynamic display, dynamic aSpell) =>
      evaluateDisplay(display);

  @override
  String evaluateForEquipment(dynamic eq, bool primary, dynamic pc) =>
      evaluate(pc);

  @override
  double? resolve(dynamic pc) => resolveDisplay(pc.getDisplay());

  double? resolveDisplay(dynamic display);

  @override
  double? resolveWithSpell(dynamic pc, dynamic aSpell) {
    return TermUtil.convertToFloat(
        originalText, evaluateWithSpell(pc, aSpell?.getSpell()));
  }

  @override
  double? resolveForEquipment(dynamic eq, bool primary, dynamic pc) {
    return TermUtil.convertToFloat(
        originalText, evaluateForEquipment(eq, primary, pc));
  }
}

// Copyright (c) 2010 Thomas Parker <thpr@users.sourceforge.net>.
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
// Translation of pcgen.core.term.PCMaxLevelTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCMaxLevelTermEvaluator extends BasePCTermEvaluator implements TermEvaluator {
  final String classKey;

  PCMaxLevelTermEvaluator(String originalText, String sourceInfo)
      : classKey = sourceInfo {
    this.originalText = originalText;
  }

  @override
  double? resolve(dynamic pc) {
    if (classKey.isEmpty) return 0.0;
    final aClass = pc.getClassKeyed(classKey);
    if (aClass == null) return 0.0;
    final level = (pc.getSpellSupport(aClass)
            .getMaxSpellLevelForClassLevel(pc.getDisplay().getLevel(aClass)) as num)
        .toInt();
    return level.toDouble();
  }

  @override
  bool isSourceDependant() => true;
}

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
// Translation of pcgen.core.term.PCCountFollowerTypeTransitiveTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pcd_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCountFollowerTypeTransitiveTermEvaluator extends BasePCDTermEvaluator implements TermEvaluator {
  final String type;
  final int index;
  final String newCount;

  PCCountFollowerTypeTransitiveTermEvaluator(
      String originalText, this.type, this.index, this.newCount) {
    this.originalText = originalText;
  }

  @override
  double? resolveDisplay(dynamic display) {
    if (display.hasFollowers() == true) {
      final aList = <dynamic>[];
      for (final follower in display.getFollowerList()) {
        if ((follower.getType().getKeyName() as String).toLowerCase() == type.toLowerCase()) {
          aList.add(follower);
        }
      }
      if (index < aList.length) {
        final follower = aList[index];
        // TODO: Requires Globals.getPCList() to find the follower's PC and
        // evaluate getVariableValue. Returns 0.0 as stub.
        return 0.0;
      }
    }
    return 0.0;
  }

  @override
  bool isSourceDependant() => false;
}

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
// Translation of pcgen.core.term.PCCountAbilitiesTypeNatureVirtualTermEvaluator

import 'package:flutter_pcgen/src/core/term/base_pc_count_abilities_type_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';

class PCCountAbilitiesTypeNatureVirtualTermEvaluator extends BasePCCountAbilitiesTypeTermEvaluator
    implements TermEvaluator {
  PCCountAbilitiesTypeNatureVirtualTermEvaluator(
      String originalText, dynamic abCat, List<String> types,
      bool visible, bool hidden) {
    this.originalText = originalText;
    this.abCat = abCat;
    this.types = types;
    this.visible = visible;
    this.hidden = hidden;
  }

  @override
  List<dynamic> getAbilities(dynamic pc) {
    // Nature.VIRTUAL
    return List.from(pc.getPoolAbilities(abCat, 'VIRTUAL'));
  }

  @override
  bool isSourceDependant() => false;
}

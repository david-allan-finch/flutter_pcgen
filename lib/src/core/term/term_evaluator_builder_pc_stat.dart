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
// Translation of pcgen.core.term.TermEvaluatorBuilderPCStat

import 'package:flutter_pcgen/src/core/term/pc_stat_base_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/pc_stat_mod_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/pc_stat_total_term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator.dart';
import 'package:flutter_pcgen/src/core/term/term_evaluator_builder.dart';

/// A TermEvaluatorBuilder for PC stat references (e.g. "STR", "STRSCORE",
/// "STR.BASE", "STRSCORE.BASE").
class TermEvaluatorBuilderPCStat implements TermEvaluatorBuilder {
  final String _pattern;
  final List<String> _keys;
  final bool _entireTerm;

  TermEvaluatorBuilderPCStat(this._pattern, this._keys, this._entireTerm);

  @override
  String getTermConstructorPattern() => _pattern;

  @override
  List<String> getTermConstructorKeys() => _keys;

  @override
  bool isEntireTerm() => _entireTerm;

  @override
  TermEvaluator? getTermEvaluator(
      String expressionString, String src, String matchedSection) {
    if (expressionString == matchedSection) {
      return PCStatModTermEvaluator(expressionString, matchedSection);
    }
    if ('$matchedSection.BASE' == expressionString) {
      return PCStatBaseTermEvaluator(expressionString, matchedSection);
    }
    final rest = expressionString.substring(matchedSection.length);
    if (rest.startsWith('SCORE')) {
      if (expressionString.endsWith('.BASE')) {
        return PCStatBaseTermEvaluator(expressionString, matchedSection);
      }
      return PCStatTotalTermEvaluator(expressionString, matchedSection);
    }
    // Starts with stat abbreviation but not a recognized pattern.
    return null;
  }
}

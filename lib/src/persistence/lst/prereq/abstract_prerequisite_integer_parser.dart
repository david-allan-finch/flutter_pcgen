// Copyright 2003 (C) Chris Ward <frugal@purplewombat.co.uk>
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
// Translation of pcgen.persistence.lst.prereq.AbstractPrerequisiteIntegerParser

import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/persistence/lst/prereq/abstract_prerequisite_parser.dart';

/// Parses prerequisites where the formula is a single integer (e.g. PRELEVEL:5).
abstract class AbstractPrerequisiteIntegerParser
    extends AbstractPrerequisiteParser {
  @override
  Prerequisite parse(
      String kind, String formula, bool invertResult, bool overrideQualify) {
    final prereq = super.parse(kind, formula, invertResult, overrideQualify);
    final n = int.tryParse(formula);
    if (n == null) {
      throw FormatException("'$formula' is not a valid integer");
    }
    prereq.operand = n.toString();
    if (invertResult) {
      prereq.operator = prereq.operator?.invert() ?? prereq.operator!;
    }
    return prereq;
  }
}

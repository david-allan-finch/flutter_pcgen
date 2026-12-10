// Missing License Header, Copyright 2016 (C) Andrew Maitland <amaitland@users.sourceforge.net>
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
// Translation of pcgen.core.analysis.RaceAlignment

import 'package:flutter_pcgen/src/cdom/base/cdom_object.dart';
import 'package:flutter_pcgen/src/core/pc_alignment.dart';
import 'package:flutter_pcgen/src/core/analysis/alignment_converter.dart';

// Checks whether a race or other CDOMObject allows a given alignment.
final class RaceAlignment {
  RaceAlignment._();

  static bool canBeAlignment(CDOMObject r, PCAlignment align) {
    if (r.hasPrerequisites()) {
      for (final prereq in r.getPrerequisiteList()) {
        if ('ALIGN'.toLowerCase() == prereq.getKind()?.toLowerCase()) {
          final mapped = AlignmentConverter.getPCAlignment(prereq.getKey());
          return align == mapped;
        }
      }
    }
    return true;
  }
}

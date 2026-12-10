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
// Translation of pcgen.core.prereq.AbstractPrerequisiteTest

import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/core/prereq/prerequisite_exception.dart';
import 'package:flutter_pcgen/src/core/prereq/prerequisite_test.dart';

/// Base class for PrerequisiteTest implementations. Provides default
/// implementations that throw unless overridden by the subclass.
abstract class AbstractPrerequisiteTest implements PrerequisiteTest {
  @override
  int passesForCharacter(
      Prerequisite prereq, dynamic character, dynamic source) {
    throw PrerequisiteException(
        '${runtimeType} does not support character-based testing');
  }

  @override
  int passesForEquipment(
      Prerequisite prereq, dynamic equipment, dynamic character) {
    if (character == null) {
      throw PrerequisiteException(
          '${runtimeType} does not support equipment-based testing');
    }
    // Fall back to character-based test with the equipment as source.
    return passesForCharacter(prereq, character, equipment);
  }

  @override
  String toHtmlString(Prerequisite prereq) {
    return 'PRE${prereq.kind?.toUpperCase() ?? ''}: ${prereq.operand}, '
        '${prereq.key} ${prereq.operator.formulaSyntax} ${prereq.operand}';
  }

  /// Helper: returns the running total clamped to 0 or 1 unless
  /// countMultiples or totalValues is set.
  int countedTotal(Prerequisite prereq, int runningTotal) {
    if (prereq.countMultiples || prereq.totalValues) return runningTotal;
    return runningTotal > 0 ? 1 : 0;
  }
}

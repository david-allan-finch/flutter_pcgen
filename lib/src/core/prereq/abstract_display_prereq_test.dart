// Copyright (c) 2012 Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.core.prereq.AbstractDisplayPrereqTest

import 'package:flutter_pcgen/src/core/prereq/abstract_prerequisite_test.dart';
import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/core/prereq/prerequisite_exception.dart';

/// Transition base class that routes prerequisite testing through a
/// CharacterDisplay instead of directly through PlayerCharacter.
abstract class AbstractDisplayPrereqTest extends AbstractPrerequisiteTest {
  @override
  final int passesForCharacter(
      Prerequisite prereq, dynamic character, dynamic source) {
    final display = character?.getDisplay();
    return passesForDisplay(prereq, display, source);
  }

  @override
  final int passesForEquipment(
      Prerequisite prereq, dynamic equipment, dynamic character) {
    final display = character?.getDisplay();
    return passesEquipmentForDisplay(prereq, equipment, display);
  }

  /// Tests the prerequisite against a CharacterDisplay.
  int passesForDisplay(
      Prerequisite prereq, dynamic display, dynamic source) {
    throw PrerequisiteException(
        '${runtimeType} does not support character display testing');
  }

  /// Tests the prerequisite against equipment using a CharacterDisplay.
  int passesEquipmentForDisplay(
      Prerequisite prereq, dynamic equipment, dynamic display) {
    if (display == null) {
      throw PrerequisiteException(
          '${runtimeType} does not support equipment testing without a character');
    }
    return passesForDisplay(prereq, display, equipment);
  }
}

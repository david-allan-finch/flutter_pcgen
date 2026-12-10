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
// Translation of pcgen.core.prereq.PrerequisiteTest

import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/core/prereq/prerequisite_exception.dart';

/// Interface for classes that can evaluate a specific kind of prerequisite.
abstract interface class PrerequisiteTest {
  /// Tests the prerequisite against a player character.
  /// Returns the number of matching items (0 = fail, >0 = pass).
  int passesForCharacter(
      Prerequisite prereq, dynamic character, dynamic source);

  /// Tests the prerequisite against a piece of equipment.
  int passesForEquipment(
      Prerequisite prereq, dynamic equipment, dynamic character);

  /// Returns an HTML description of the prerequisite.
  String toHtmlString(Prerequisite prereq);

  /// Returns the kind of prerequisite this tester handles (e.g. 'CLASS').
  String kindHandled();
}

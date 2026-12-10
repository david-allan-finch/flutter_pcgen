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
// Translation of pcgen.persistence.lst.prereq.PrerequisiteParserInterface

import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';

/// Interface for classes that parse PRExxx prerequisite tokens from LST files.
abstract interface class PrerequisiteParserInterface {
  /// Returns the list of prerequisite kind strings this parser handles
  /// (without the "PRE" prefix, e.g. ["STAT", "STATGTEQ"]).
  List<String> kindsHandled();

  /// Parses [formula] for the given [kind] into a Prerequisite object.
  ///
  /// [invertResult] — if true, invert the operator.
  /// [overrideQualify] — enforce even in the presence of QUALIFY tags.
  Prerequisite parse(
      String kind, String formula, bool invertResult, bool overrideQualify);
}

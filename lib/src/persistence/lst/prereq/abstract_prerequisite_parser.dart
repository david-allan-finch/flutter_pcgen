// Copyright 2001 (C) Bryan McRoberts <merton_monk@yahoo.com>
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
// Translation of pcgen.persistence.lst.prereq.AbstractPrerequisiteParser

import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/persistence/lst/prereq/prerequisite_parser_interface.dart';

/// Abstract base for prerequisite parsers. Validates the kind against
/// [kindsHandled] and builds a base Prerequisite with kind and overrideQualify set.
abstract class AbstractPrerequisiteParser implements PrerequisiteParserInterface {
  @override
  Prerequisite parse(
      String kind, String formula, bool invertResult, bool overrideQualify) {
    final handled =
        kindsHandled().any((k) => k.toLowerCase() == kind.toLowerCase());
    if (!handled) {
      throw ArgumentError(
          '${runtimeType} cannot parse a Prerequisite tag of "$kind:$formula"');
    }
    final prereq = Prerequisite()
      ..kind = kind
      ..overrideQualify = overrideQualify;
    return prereq;
  }

  /// Checks that [value] uses [separator] correctly (not at start/end, no doubles).
  /// Returns an error message string on failure, or null on success.
  String? checkForIllegalSeparator(String kind, String separator, String value) {
    if (value.startsWith(separator)) {
      return 'PRE$kind arguments may not start with $separator : $value';
    }
    if (value.endsWith(separator)) {
      return 'PRE$kind arguments may not end with $separator : $value';
    }
    if (value.contains('$separator$separator')) {
      return 'PRE$kind arguments uses double separator $separator$separator : $value';
    }
    return null;
  }
}

// Copyright 2004 (C) Frugal <frugal@purplewombat.co.uk>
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
// Translation of pcgen.persistence.lst.output.prereq.AbstractPrerequisiteWriter

import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/core/prereq/prerequisite_operator.dart';

/// Base class for Prerequisite LST serialisers. Provides operator validation.
class AbstractPrerequisiteWriter {
  /// Throws if [prereq]'s operator is not in [comparators].
  void checkValidOperator(
      Prerequisite prereq, List<PrerequisiteOperator> comparators) {
    for (final comparator in comparators) {
      if (prereq.operator == comparator) return;
    }
    final kind = prereq.kind?.toUpperCase() ?? '<NULL>';
    final ops = comparators.map((c) => c.toString()).join(', ');
    throw StateError(
        'Cannot write token: LST syntax only supports $ops operators for PRE$kind: $prereq');
  }

  /// Override in subclasses to handle special-case output.
  bool specialCase(StringSink writer, Prerequisite prereq) => false;
}

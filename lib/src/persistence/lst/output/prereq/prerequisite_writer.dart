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
// Translation of pcgen.persistence.lst.output.prereq.PrerequisiteWriter

import 'package:flutter_pcgen/src/core/prereq/prerequisite.dart';
import 'package:flutter_pcgen/src/persistence/lst/output/prereq/prerequisite_writer_factory.dart';

/// Serialises Prerequisite objects back to their LST string representation.
class PrerequisiteWriter {
  void write(StringSink writer, Prerequisite prereq) {
    final factory = PrerequisiteWriterFactory.getInstance();
    final w = factory.getWriter(prereq.kind);
    if (w == null) {
      throw StateError(
          'Can not find a Writer for prerequisites of kind: ${prereq.kind}');
    }
    w.write(writer, prereq);
  }

  /// Converts a list of prerequisites to a pipe-separated LST string.
  String getPrerequisiteString(List<Prerequisite> prereqs) =>
      _getPrereqString(prereqs, '|');

  static String prereqsToString(dynamic pObj) {
    if (pObj.hasPrerequisites()) {
      final writer = PrerequisiteWriter();
      return writer._getPrereqString(
          List<Prerequisite>.from(pObj.getPrerequisiteList()), '\t');
    }
    return '';
  }

  String _getPrereqString(List<Prerequisite> prereqs, String separator) {
    if (prereqs.isEmpty) return '';
    final results = <String>{};
    for (final prereq in prereqs) {
      final sb = StringBuffer();
      write(sb, prereq);
      results.add(sb.toString());
    }
    final sorted = results.toList()..sort();
    return sorted.join(separator);
  }
}

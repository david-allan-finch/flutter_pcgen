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
// Translation of pcgen.persistence.lst.output.prereq.PrerequisiteWriterFactory

import 'package:flutter_pcgen/src/persistence/lst/output/prereq/prerequisite_writer_interface.dart';

/// Singleton factory that maps Prerequisite kind strings to their LST writers.
class PrerequisiteWriterFactory {
  static PrerequisiteWriterFactory? _instance;

  final Map<String, PrerequisiteWriterInterface> _parserLookup = {};

  PrerequisiteWriterFactory._();

  static PrerequisiteWriterFactory getInstance() =>
      _instance ??= PrerequisiteWriterFactory._();

  PrerequisiteWriterInterface? getWriter(String? kind) {
    if (kind == null) {
      // Equivalent to Java's new PreMultWriter()
      // TODO: return PreMultWriter() once translated
      return null;
    }
    return _parserLookup[kind.toLowerCase()];
  }

  void register(PrerequisiteWriterInterface writer) {
    _parserLookup[writer.kindHandled().toLowerCase()] = writer;
  }

  static void clear() {
    _instance?._parserLookup.clear();
  }
}

// Copyright 2016 (C) Tom Parker <thpr@users.sourceforge.net>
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
// Translation of pcgen.cdom.format.table.ColumnFormatFactory

import 'package:flutter_pcgen/src/cdom/format/table/column_format_manager.dart';

/// Builds ColumnFormatManager objects for a given column sub-format name.
class ColumnFormatFactory {
  final dynamic columnFormat;

  ColumnFormatFactory(this.columnFormat);

  /// Builds a ColumnFormatManager for the given sub-format name.
  ColumnFormatManager build(String subFormatName, dynamic library) {
    if (subFormatName.toUpperCase().contains('COLUMN[')) {
      throw ArgumentError(
          'Column Subformat not supported: $subFormatName may not contain COLUMN inside COLUMN');
    }
    final formatManager = library.getFormatManager(subFormatName);
    return ColumnFormatManager(columnFormat, formatManager);
  }

  String get builderBaseFormat => 'COLUMN';
}

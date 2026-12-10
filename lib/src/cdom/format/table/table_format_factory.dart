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
// Translation of pcgen.cdom.format.table.TableFormatFactory

import 'package:flutter_pcgen/src/cdom/format/table/table_format_manager.dart';

/// Builds TableFormatManager objects for a given lookup column sub-format name.
class TableFormatFactory {
  final dynamic tableFormat;

  TableFormatFactory(this.tableFormat);

  /// Builds a TableFormatManager for the given sub-format name.
  TableFormatManager build(String subFormatName, dynamic library) {
    if (subFormatName.toUpperCase().contains('TABLE[')) {
      throw ArgumentError(
          'Multidimensional Table format not supported: $subFormatName may not contain brackets');
    }
    return TableFormatManager(tableFormat, library.getFormatManager(subFormatName));
  }

  String get builderBaseFormat => 'TABLE';
}
